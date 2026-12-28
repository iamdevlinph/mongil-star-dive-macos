# Private Mac launcher engine. Executed only from the signed app resources.
use strict;
use warnings;
use 5.020;
use FindBin qw($RealBin);
use Cwd qw(abs_path);
use File::Basename qw(dirname basename);
use File::Temp qw(tempdir tempfile);
use File::Copy qw(copy);
use Fcntl qw(:flock :DEFAULT);
use Digest::SHA ();
use POSIX qw(WNOHANG);
use Time::HiRes qw(time sleep);
use JSON::PP qw(encode_json);
use Encode qw(decode encode FB_CROAK);

my $storage = dirname(abs_path(__FILE__)).'/MongilStorage.pm';
require $storage;
MongilStorage->import(qw(present owned_dir owned_file identity children small_file lock_test check_idle));
my $version = '0.2.0';
my $action;
my $archive;
my $legacy_hash = '8995b60b4fa1eb82e1581173fb558cee40c3d5f0cc7be97677387e8553b076fd';
my $probe_hash = '02c3e40c6a94189b2639f66cc5cefc12f3c9974bea55f32c10cb8a6e44509ffd';
my $publisher = 'https://apis.netmarble.com/cpplauncher/view/launcher/download';
my $official = 'https://stardive.netmarble.com/en/pcplay';
my %assets = (
  wine => ['Wine 12.0-rc3 + DXMT 0.81 (BrokeMyArm)', 'runtime-1936ca18.tar.xz',
    'https://github.com/Radikahn/brokeMyArm/releases/download/engine-wine-12.0-rc3-dxmt-0.81-1936ca18/local-wine-12.0-rc3-dxmt-0.81-1936ca18.tar.xz',
    'c4aa30e05346f23097f627e463846bc2c01945292930f9809126e3d710f64335'],
  x86 => ['Visual C++ 2022 x86', 'VC_redist.x86.exe',
    'https://download.visualstudio.microsoft.com/download/pr/73aabf2e-9532-4f68-99f7-3247081a619c/0C09F2611660441084CE0DF425C51C11E147E6447963C3690F97E0B25C55ED64/VC_redist.x86.exe',
    '0c09f2611660441084ce0df425c51c11e147e6447963c3690f97e0b25c55ed64'],
  x64 => ['Visual C++ 2022 x64', 'VC_redist.x64.exe',
    'https://download.visualstudio.microsoft.com/download/pr/73aabf2e-9532-4f68-99f7-3247081a619c/CC0FF0EB1DC3F5188AE6300FAEF32BF5BEEBA4BDD6E8E445A9184072096B713B/VC_redist.x64.exe',
    'cc0ff0eb1dc3f5188ae6300faef32bf5beeba4bdd6e8e445a9184072096b713b'],
);

# Only typed progress and error codes go into the shareable report.
my ($home, $base, $drive, $prefix, $cache, $engine, $wine, $server, $report, $lock);
my ($phase, $check_only, $plain, $basic_ui) = ('Startup',0,0,0);
my ($retry_setup, $last_setup_hash) = (0, '');
my $path = '/usr/bin:/bin:/usr/sbin:/sbin';
my $t0 = time;
my @history;
my $temp;
my $child;
my $system = '/usr/bin';
sub clock_text { sprintf '%02d:%02d', int((time-$t0)/60), int(time-$t0)%60 }
sub style { my ($s,$str) = @_; return $plain ? $str : "\e[".$s."m".$str."\e[0m" }
sub sayline { print '  ', @_, "\n" }
sub info { sayline('   ', @_) }
sub atomic {
    my ($name,$contents) = @_;
    die "Refused to replace a symbolic link.\n" if -l $name;
    my ($fh,$new) = tempfile('.mongil-XXXXXX', DIR => dirname($name), UNLINK => 0);
    binmode $fh;
    print {$fh} $contents or die "Unable to write. Check free space.\n";
    close($fh) && rename($new,$name) or die "Unable to save a file. Check free space and permissions.\n";
}
sub record {
    my ($what) = @_;
    push @history, clock_text().'  '.$what;
    return unless $report;
    atomic($report, "Mongil Launcher  $version\n".join("\n",@history)."\n");
}
sub stage {
    my ($n,$s) = @_;
    $phase = $s;
    print "\n";
    sayline(style('1;36', "[$n/6]"), '  ', style('1',$s));
    record("$n/6  $s");
}
sub good { record("OK   $_[0]"); info(style('1;32','OK'), "  $_[0]") }
sub caution { record("NOTE $_[0]"); info(style('1;33','!'), "   $_[0]") }
sub fail { die "STOP  $_[0]\n" }
sub digest {
    my ($name) = @_;
    open my $fd,'<:raw',$name or fail('Cannot read the downloaded file.');
    my $out = Digest::SHA->new(256)->addfile($fd)->hexdigest;
    close $fd;
    return $out;
}
sub readfile {
    my ($p) = @_;
    open(my $fh, '<:raw', $p) or fail('Could not read a local settings file.');
    local $/;
    my $s = <$fh>;
    close $fh;
    return $s // '';
}
sub inside {
    my ($root,$p) = @_;
    my $target = abs_path($p);
    my $head = abs_path($root);
    return defined($target) && defined($head) && index($target,"$head/")==0;
}
sub safe_dir {
    # Create directories one level at a time. Do not follow Wine's shell-folder links.
    my ($root, $dir) = @_;
    fail('Outside the data folder.') if index($dir,"$root/") != 0;
    my $cur = $root;
    for my $part (split m{/}, substr($dir,length($root)+1)) {
        fail('Unexpected folder name.') if $part =~ m{\A(?:\.|\.\.|)\z};
        $cur .= "/$part";
        fail('An unexpected link was found in the data folder.') if -l $cur;
        next if -d $cur;
        mkdir($cur,0700) or fail('Cannot create the installation directories. Check space and permissions.');
    }
    return $cur;
}
sub small_output {
    # Used only with system tools whose output is short. No shell interpolation.
    my @cmd = @_;
    open(my $fd, '-|', @cmd) or return '';
    local $/;
    my $v = <$fd> // '';
    return '' unless close($fd);
    $v =~ s/[\r\n]+$//;
    return $v;
}
sub status_code { $_[0] < 0 ? 127 : (($_[0] & 127) ? 128+($_[0]&127) : $_[0] >> 8) }
sub spawn {
    my ($dir,$log,@cmd) = @_;
    my $pid = fork();
    fail('Cannot start the next task.') unless defined $pid;
    if (!$pid) {
        $SIG{INT}=$SIG{HUP}=$SIG{TERM}='DEFAULT';
        POSIX::setsid();
        if (defined($wine) && ($cmd[0] eq $wine || $cmd[0] eq $server)) {
            # Wine inherits a minimal environment and a disposable home for shell folders.
            # Keep Terminal secrets and unrelated compatibility settings out of the bottle.
            my %env;
            for my $key (qw(USER LOGNAME PATH LANG TMPDIR WINEPREFIX WINEARCH WINEDEBUG WINEDLLOVERRIDES DXMT_LOG_LEVEL),
                         grep { /^LC_[A-Z_]+$/ } keys %ENV) {
                $env{$key}=$ENV{$key} if exists $ENV{$key};
            }
            $env{HOME}="$base/WineHome";
            $env{TMPDIR}="$base/Temp/";
            $env{XDG_CACHE_HOME}="$base/WineHome/.cache";
            $env{DXMT_SHADER_CACHE_PATH}="$base/ShaderCache";
            $env{LANG} ||= 'en_US.UTF-8';
            %ENV=%env;
        }
        chdir $dir or POSIX::_exit(126);
        open STDIN,'<','/dev/null' or POSIX::_exit(126);
        open STDOUT,'>', $log or POSIX::_exit(126);
        open STDERR,'>&STDOUT' or POSIX::_exit(126);
        exec { $cmd[0] } @cmd or POSIX::_exit(127);
    }
    return $pid;
}
sub waitcode {
    my ($pid) = @_;
    my $p = waitpid($pid,WNOHANG);
    return undef if $p==0;
    return $p<0 ? 127 : status_code($?);
}
sub stop_task {
    my ($pid) = @_;
    return unless $pid;
    # A timeout only ends our direct tool invocation. No system-wide Wine commands.
    kill 'TERM',$pid;
    for (1..15) { return if defined waitcode($pid); sleep 0.1 }
    kill 'KILL',$pid;
    waitpid($pid,0);
}
sub run_stage {
    my ($label,$limit,@cmd) = @_;
    my $file = "$temp/step.txt";
    $child = spawn("$base/Temp",$file,@cmd);
    my $start = time;
    my $display = 0;
    while (1) {
        my $rc = waitcode($child);
        if (!defined $rc && time-$start>$limit) {
            stop_task($child);
            $rc = 124;
        }
        if (defined $rc) {
            undef $child;
            print "\r\e[K" if $display && !$plain;
            my $out = (-f $file && -s $file < 8*1024*1024) ? readfile($file) : '';
            unlink $file;
            if ($rc && $rc != 73) {
                for my $hint (
                    [qr/Library not loaded|dyld\[/i,'Mac runtime dependency missing'],
                    [qr/bad CPU type|wrong architecture/i,'CPU translation failed'],
                    [qr/failed to load.*winemetal|winemetal\.so.*not found/i,'WineMetal failed to load'],
                    [qr/err:module:import_dll|c0000135/i,'Windows DLL missing'],
                    [qr/failed to create.*device|no.*metal device/i,'Metal device unavailable'],
                    [qr/err:macdrv|nodrv_CreateWindow/i,'Window driver unavailable'],
                    [qr/no space left/i,'Storage full'],
                    [qr/permission denied|operation not permitted/i,'File access denied']
                ) {
                    if ($out =~ $hint->[0]) { caution($hint->[1]); last }
                }
            }
            return wantarray ? ($rc,$out) : $rc;
        }
        if (!$plain && int(time-$start)>$display) {
            $display = int(time-$start);
            printf "\r     %s  %ds  ", $label, $display;
        }
        sleep 0.14;
    }
}
sub required {
    my ($label,$limit,@cmd) = @_;
    my $rc = run_stage($label,$limit,@cmd);
    fail("$label timed out. Close the setup windows and retry.") if $rc==124;
    fail("$label failed (exit $rc).") if $rc;
}
sub disk_free {
    my $df = small_output('/bin/df','-kP',$home);
    my ($kb) = $df =~ /^\S+\s+\d+\s+\d+\s+(\d+)\s+\d+%/m;
    return defined($kb) ? int($kb*1024/1_000_000_000) : undef;
}
# Every operation except an explicitly selected import is confined to one fixed root.
sub locate {
    fail('Use an Apple silicon Mac.') unless $^O eq 'darwin';
    fail('Run as your normal Mac user.') if $> == 0;
    $home = abs_path($ENV{HOME} // '') // '';
    fail('Could not locate your home directory.') unless $home =~ m{^/[^/]} && owned_dir($home);
    my $support = "$home/Library/Application Support";
    for my $p ("$home/Library",$support) {
        fail('Check the Application Support folder and its permissions.') unless owned_dir($p);
    }
    $base = "$support/Mongil Launcher";
    $prefix = "$base/Bottle";
    $drive = "$prefix/drive_c";
    $engine = "$base/Engine-1936ca18";
}

sub acquire {
    my ($where) = @_;
    fail('Unrecognized installation. Check the folder and its permissions.')
        unless owned_dir($where) && small_file("$where/.mongil-mac-test",128) eq MongilStorage::marker_text();
    $lock = lock_test($where);
    fail('Unexpected link in the Wine installation.') if -l "$where/Bottle/drive_c";
}

sub read_state {
    my %result = (state=>'empty', engine=>0, report=>0, free=>disk_free());
    if (present($base)) {
        acquire($base);
        $result{state} = find_launcher() ? (game_dirs() ? 'game' : 'launcher') : 'partial';
        $result{engine} = complete_engine($engine) ? 1 : 0;
        $result{report} = owned_file("$base/Mongil-Report.txt") ? 1 : 0;
    }
    print encode_json(\%result), "\n";
}

sub transfer {
    my ($chosen) = @_;
    fail('A managed installation already exists. Nothing was replaced.') if present($base);
    fail('Select your original v0.1.2 folder or its Mongil Data folder.')
        unless defined $chosen && $chosen =~ m{^/} && owned_dir($chosen);
    my $kit = basename($chosen) eq 'Mongil Data' ? dirname($chosen) : $chosen;
    $kit = abs_path($kit) // '';
    fail('Choose the extracted v0.1.2 kit outside Trash.')
        if !$kit || !owned_dir($kit) || $kit =~ m{/(?:\.Trash|\.Trashes)(?:/|\z)};
    my $proof = "$kit/Support/Mongil.pl";
    fail('This is not the original v0.1.2 kit. Select the folder containing Support and Mongil Data.')
        unless owned_dir("$kit/Support") && owned_file($proof) && -s $proof < 1_000_000 && digest($proof) eq $legacy_hash;
    my $src = "$kit/Mongil Data";
    acquire($src);
    fail('The selected installation has no complete Wine engine or Windows profile.')
        unless complete_engine("$src/Engine-1936ca18") && owned_file("$src/Bottle/system.reg");
    fail('The installation is on another volume. Move the whole kit to your home disk first.')
        unless (stat $src)[0] == (stat dirname($base))[0];
    my $id = identity($src);
    check_idle($src);
    lock_test($src,$lock);
    fail('A folder changed during import. Try again.') if present($base) || identity($src) ne $id;
    rename($src,$base) or fail('Move failed. Check that the folder is writable and on this volume.');
    # If the home-link repair fails, restore the original location. Rewritten
    # relative links work at either path. The game and registry are never copied.
    my $ok = eval {
        lock_test($base,$lock);
        $temp = tempdir('work-XXXXXXXX', DIR=>$base, CLEANUP=>1);
        update_moved_links($src);
        1;
    };
    if (!$ok) {
        my $why = $@;
        rmdir $temp if $temp;
        fail('Data moved but link repair failed. Inspect Mongil Launcher in Application Support.')
            unless !present($src) && identity($base) eq $id && rename($base,$src);
        die $why;
    }
    info('Imported your existing Wine profile and game files. No installers were started.');
}

sub trash_data {
    acquire($base);
    my $id = identity($base);
    check_idle($base);
    lock_test($base,$lock);
    fail('The data folder changed. Please retry.') unless $id eq identity($base);
    fail('macOS Trash is unavailable.') unless -x "$system/trash";
    my $rc = system("$system/trash",'-s',$base);
    fail('Check Trash and Application Support. Could not confirm removal.') if $rc || present($base);
    info('Game data moved to Trash.');
}

sub update_moved_links {
    my ($old) = @_;
    return unless owned_dir($drive) && owned_dir("$drive/users");
    my $previous = "$old/WineHome";
    for my $user (users()) {
        next unless owned_dir($user);
        for my $name (qw(Desktop Documents Downloads Music Pictures Videos)) {
            my $link = "$user/$name";
            next unless -l $link && (readlink($link) // '') eq "$previous/$name";
            next unless owned_dir("$base/WineHome/$name");
            my $stage = "$temp/new-link";
            symlink("../../../../WineHome/$name", $stage) or fail('Cannot prepare the moved Wine home folder link.');
            fail('A Wine folder link changed during migration. Please try again.')
                unless (readlink($link) // '') eq "$previous/$name";
            rename($stage,$link) or fail('Unable to update the moved Wine home folder link.');
        }
    }
}

sub prepare {
    if ($archive && !-d $engine) {
        fail('Choose the exact Wine + DXMT archive from the runtime release.')
            unless owned_file($archive) && -s $archive <= 700_000_000;
        # Check before creating a fresh root, then recheck the staged copy before extraction.
        info('Checking the selected Wine archive');
        fail('Wrong or damaged runtime. Select the 1936ca18 archive.') unless digest($archive) eq $assets{wine}[3];
    }
    if (present($base)) {
        acquire($base);
        check_idle($base);
    } else {
        fail('No installation found. Import v0.1.2 or choose a new install.')
            unless $action eq '--setup' && $archive;
        mkdir($base,0700) or fail('Could not create the private data folder.');
        sysopen($lock, "$base/session.lock", O_CREAT|O_EXCL|O_WRONLY|O_NOFOLLOW,0600)
            or fail('Cannot create the session lock.');
        flock($lock, LOCK_EX|LOCK_NB) or fail('Another launcher is running.');
        atomic("$base/.mongil-mac-test",MongilStorage::marker_text());
    }
    fail('Open Setup to select the Wine archive first.') unless -d $engine || $archive;
    fail('Netmarble is missing. Choose Finish setup.') if ($action eq '--open' || $basic_ui) && !find_launcher();
    set_roots();
    safe_dir($base,"$base/Temp");
    $temp = tempdir('work-XXXXXXXX', DIR=>$base, CLEANUP=>1);
    read_prior_setup();
    $report = "$base/Mongil-Report.txt";
    if (-f $report && !-l $report) {
        rename($report, "$base/Previous-Report.txt") or fail('Unable to rotate the previous report.');
    }
    chdir $base or fail('Cannot open the private data folder.');
    $ENV{PATH} = $path;
    delete @ENV{grep { /^(?:WINE|DXMT|DXVK|DYLD_|VK_|PROTON_|STEAM_COMPAT_|CX_|LD_PRELOAD|TAR_OPTIONS|CURL_CA_BUNDLE|SSL_CERT_)|^TAPE$/ } keys %ENV};
    $ENV{WINEPREFIX} = $prefix;
    $ENV{WINEARCH} = 'win64';
    $ENV{WINEDEBUG} = 'fixme-all';
    $ENV{WINEDLLOVERRIDES} = 'winemenubuilder.exe=d';
    $ENV{DXMT_LOG_LEVEL} = 'error';
}
sub set_roots {
    $cache = safe_dir($base, "$base/Downloads");
    safe_dir($base,"$base/WineHome");
    safe_dir($base,"$base/ShaderCache");
    $prefix = safe_dir($base,"$base/Bottle");
    $drive = "$prefix/drive_c";
    $engine = "$base/Engine-1936ca18";
    fail('Unexpected Wine folder link.') if -l $engine || -l $drive;
}
sub preflight {
    stage(1,'Your Mac');
    my $os = small_output("$system/sw_vers",'-productVersion');
    fail('This app targets macOS 15 or newer.') unless $os =~ /\A(\d+)(?:\.\d+){0,2}\z/ && $1>=15;
    fail('An Apple silicon Mac is required.') unless small_output('/usr/sbin/sysctl','-n','hw.optional.arm64') eq '1';
    my $chip = small_output('/usr/sbin/sysctl','-n','machdep.cpu.brand_string');
    $chip = 'Apple silicon' unless $chip =~ /\AApple M\d+(?: (?:Pro|Max|Ultra))?\z/;
    good("$chip, macOS $os");
    my $gb = disk_free();
    if (defined($gb)) {
        record("Free space $gb GB");
        info("$gb GB available");
        fail('Please free at least 4 GB for the first setup.') if $gb<4 && !-d $engine;
        caution('Netmarble lists 20 GB minimum and 50 GB recommended for the game. Check space before installing.') if $gb<50 && !-f "$base/game-seen" && !$check_only;
    }
    fail('Missing or changed graphics checker. Reinstall the Mac app.')
        unless -f "$RealBin/GraphicsCheck.exe" && digest("$RealBin/GraphicsCheck.exe") eq $probe_hash;
    if (system("$system/arch",'-x86_64',"$system/true") != 0) {
        fail('Rosetta is required. In Terminal run /usr/sbin/softwareupdate --install-rosetta and review the Apple prompt.');
    }
    good('Rosetta can run Intel code');
}


sub netmarble_url {
    return $_[0] =~ m{\Ahttps://(?:[a-z0-9-]+\.)*netmarble\.com(?::443)?/[^\s\\]*\z}i;
}
sub download {
    my ($url,$dest,$pinned) = @_;
    my $max = $pinned ? 700_000_000 : 450_000_000;
    for my $hop (0..6) {
        return 'unrecognized publisher redirect' if !$pinned && !netmarble_url($url);
        unlink $dest if -f $dest;
        my @cmd = ("$system/curl",'-q','--proto','=https','--proto-redir','=https',
            '--connect-timeout','25','--max-time','1800','--retry','2','--speed-limit','512','--speed-time','60',
            '--max-filesize',$max,'--fail','--show-error',($plain ? '--silent' : '--progress-bar'),
            '--output',$dest,'--write-out',"%{http_code}\n%{redirect_url}",'--user-agent',
            'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) MongilLauncher/0.2');
        push @cmd, '--location','--max-redirs','7' if $pinned;
        push @cmd, '--url',$url;
        my $reply = small_output(@cmd);
        my ($http,$next) = split /\n/,$reply,2;
        return 'network or server error' unless $http && $http =~ /^\d{3}$/;
        return '' if $http eq '200' && -s $dest && -s $dest <= $max;
        return "HTTP $http" unless !$pinned && $http =~ /^(301|302|303|307|308)$/ && $next;
        $url = $next;
    }
    return 'redirect limit';
}
sub pinned {
    my ($id) = @_;
    my ($name,$file,$url,$sha) = @{$assets{$id}};
    my $dst = "$cache/$file";
    fail('Unexpected cache link.') if -l $dst;
    if (-f $dst && digest($dst) eq $sha) {
        good("$name verified from cache");
        return $dst;
    }
    info("Downloading $name");
    my $part = "$temp/$file.part";
    my $reason = download($url,$part,1);
    fail("$name download failed ($reason). Check your connection and try again.") if $reason;
    fail("$name checksum mismatch. The download was rejected.") unless digest($part) eq $sha;
    rename($part,$dst) or fail("Could not save $name.");
    good("$name verified (SHA-256)");
    return $dst;
}
sub file_copy {
    my ($src,$dst) = @_;
    fail('Missing required runtime component ('.basename($src).').') unless -s $src && -f $src;
    fail('Unexpected component link.') if present($dst) && !owned_file($dst);
    return if -f $dst && -s $src == -s $dst && digest($src) eq digest($dst);
    my ($out,$new) = tempfile('.mongil-XXXXXX', DIR=>dirname($dst), UNLINK=>1);
    binmode $out;
    copy($src,$out) && close($out) or fail('Cannot copy '.basename($src).'. Check storage.');
    fail('Incomplete local copy of '.basename($src).'.') if digest($src) ne digest($new);
    rename($new,$dst) or fail('Cannot save '.basename($src).'. Check permissions.');
}
# The x86_64 engine contains DXMT built against its own Mac window driver.
sub complete_engine {
    my ($root) = @_;
    for my $file ('bin/wine','bin/wineserver','lib/wine/x86_64-unix/winemetal.so',
                  'lib/wine/x86_64-unix/winemac.so',
                  map { my $arch=$_; map { "lib/wine/$arch/$_" } qw(dxgi.dll d3d10core.dll d3d11.dll winemetal.dll) }
                  qw(x86_64-windows i386-windows)) {
        return 0 unless -s "$root/$file" && inside($root,"$root/$file");
    }
    return -x "$root/bin/wine" && -x "$root/bin/wineserver";
}
sub runtime {
    stage(2,'Private Wine and Metal runtime');
    if (!-d $engine) {
        fail('Choose the exact Wine + DXMT archive from the runtime release.') unless $archive && owned_file($archive) && -s $archive <= 700_000_000;
        my $winefile = "$temp/runtime.tar.xz";
        copy($archive,$winefile) or fail('Could not stage the selected runtime.');
        fail('Wrong or damaged runtime. Select the 1936ca18 archive.') unless digest($winefile) eq $assets{wine}[3];
        good('Runtime archive verified (SHA-256)');
        my $stage = safe_dir($temp,"$temp/engine");
        required('Unpacking Wine and DXMT',300,"$system/tar",'-xf',$winefile,'-C',$stage);
        my $dir="$stage/local-wine-12.0-rc3-dxmt-0.81-1936ca18";
        fail('Unexpected combined Wine and DXMT archive layout.') unless !-l $dir && complete_engine($dir);
        rename($dir,$engine) or fail('Cannot finish the runtime installation.');
        unlink $winefile;
    } else { good('Reusing the existing Wine and DXMT installation') }
    my $root = $engine;
    fail('The private Wine runtime is incomplete. Back up the data and see Help and Requirements.') unless complete_engine($root);
    $wine = "$root/bin/wine";
    $server = "$root/bin/wineserver";
    $ENV{PATH} = "$root/bin:$path";
    my ($rc,$ver) = run_stage('Starting Wine',45,$wine,'--version');
    fail("Cannot run the Wine binary (exit $rc). Check macOS alerts and Rosetta.") if $rc || !length($ver);
    good('Wine 12.0-rc3 and DXMT 0.81 ready');
    my $idle = run_stage('Checking prior session',6,$server,'-w');
    fail('The private bottle is still in use. Quit the game and Netmarble from the tray, then try again.') if $idle==124;
    my $profile_ready = -f "$prefix/system.reg" && -d "$drive/windows/system32" && -d "$drive/windows/syswow64";
    if (!$profile_ready) {
        info('Creating the private bottle. Wine may open a setup window.');
        required('Wine setup',240,$wine,'wineboot','-u');
        fail('Wine did not create a 64-bit bottle.') unless -f "$prefix/system.reg" && -d "$drive/windows/system32" && -d "$drive/windows/syswow64";
    }
    if (!$profile_ready || small_file("$prefix/.initialized",128) ne "1936ca18\n") {
        # A prior run can end between wineboot, winecfg and the completion
        # marker. Query the existing profile before changing the version.
        my $already_win10 = 0;
        if ($profile_ready) {
            my ($rc,$current) = run_stage('Checking Windows version',45,$wine,'winecfg','-v');
            $current =~ s/\0//g;
            fail('Could not verify the existing Windows profile. Quit this Wine session and retry.')
                if $rc || $current !~ /^\s*win[a-z0-9.]+\s*$/mi;
            $already_win10 = $current =~ /^\s*win10\s*$/mi;
            good('Found a Windows profile left by the previous setup');
        }
        required('Windows 10 mode',90,$wine,'winecfg','-v','win10') unless $already_win10;
        atomic("$prefix/.initialized","1936ca18\n");
    } else { good('Reusing the initialized Windows profile') }
    for my $pair (['x86_64-windows','system32'],['i386-windows','syswow64']) {
        my ($arch,$target) = @$pair;
        my $sys = safe_dir($prefix,"$drive/windows/$target");
        for my $dll (qw(d3d11.dll dxgi.dll winemetal.dll d3d10core.dll)) {
            my ($src,$dst) = ("$root/lib/wine/$arch/$dll","$sys/$dll");
            next if -f $dst && digest($src) eq digest($dst);
            fail('Unexpected Wine library link.') if -l $dst;
            file_copy($src,$dst);
        }
    }
    good('Separate 64-bit Windows 10 bottle');
}
sub graphics_check {
    stage(3,'DirectX 11 graphics check');
    my $dir = safe_dir($prefix,"$drive/MongilCheck");
    file_copy("$RealBin/GraphicsCheck.exe","$dir/GraphicsCheck.exe");
    info('A small teal window should appear briefly.');
    my $rc = run_stage('Presenting a window',90,$wine,'C:\MongilCheck\GraphicsCheck.exe');
    my %problems = (
        41=>'hardware device or window presentation setup failed', 42=>'feature level below 11.0',
        43=>'WineMetal did not load',44=>'back buffer unavailable',
        45=>'Windows could not create a window',46=>'render target creation failed',
        47=>'no successful window presentation',
        124=>'the graphics check timed out',
    );
    fail('Graphics check stopped ('.$rc.'). '.($problems{$rc}//'No verified graphics result.'). ' No game download was started.') unless $rc==73;
    good('D3D11 level 11.0, WineMetal and window presentation call succeeded');
}
sub vc_registered {
    my ($arch) = @_;
    my $uncertain = 0;
    for my $view ($arch eq 'x86' ? (32,64) : (64,32)) {
        my ($rc,$out) = run_stage('Checking Visual C++',30,$wine,'reg','query',
            'HKLM\Software\Microsoft\VisualStudio\14.0\VC\Runtimes\\'.$arch,'/v','Installed',"/reg:$view");
        $out =~ s/\0//g;
        return 1 if !$rc && $out =~ /Installed\s+REG_DWORD\s+(?:0x)?0*1\b/i;
        $uncertain = 1 if $rc > 1 || (!$rc && $out !~ /Installed\s+REG_DWORD\s+(?:0x)?0+\b/i);
    }
    fail("Could not read the Visual C++ $arch status. No installer was started for it. Close Wine and retry.") if $uncertain;
    return 0;
}
sub vc_support {
    stage(4,'Microsoft Visual C++ runtimes');
    for my $arch ('x86','x64') {
        my $name = $assets{$arch}[0];
        if (vc_registered($arch)) { good("$name already registered"); next }
        my $file = pinned($arch);
        my $dir = safe_dir($prefix,"$drive/MongilCheck");
        my $local = "$dir/VC_redist.$arch.exe";
        file_copy($file,$local);
        info("Installing $name in the private bottle");
        my $rc = run_stage($name,360,$wine,'C:\MongilCheck\VC_redist.'.$arch.'.exe','/install','/passive','/norestart');
        unlink $local;
        my $installed = vc_registered($arch);
        fail("$name could not be confirmed (exit $rc). Close any setup windows and retry.") unless $installed;
        unlink $file;
        good("$name registered");
    }
    # Prefer Microsoft's libraries, with Wine's built-ins available as a fallback.
    $ENV{WINEDLLOVERRIDES} .= ';msvcp140,msvcp140_1,msvcp140_2,vcruntime140,vcruntime140_1,concrt140=n,b';
}


# Change only the RHI preference. Keep other sections, BOM and line endings intact.
sub dx11_ini {
    my ($raw) = @_;
    my ($text,$charset,$bom) = ($raw,'','');
    if ($text =~ s/^\xFF\xFE//) { $charset='UTF-16LE'; $bom="\xFF\xFE"; }
    elsif ($text =~ s/^\xFE\xFF//) { $charset='UTF-16BE'; $bom="\xFE\xFF"; }
    elsif ($text =~ s/^\xEF\xBB\xBF//) { $bom="\xEF\xBB\xBF"; }
    $text = decode($charset,$text,FB_CROAK) if $charset;
    fail('Unknown game settings format. Existing file kept.') if $text =~ /\0/;
    my $eol = $text =~ /(\r\n|\n|\r)/ ? $1 : "\r\n";
    my $active = 0;
    my $wrote = 0;
    my $saw = 0;
    my $out = '';
    my $append = sub {
        $out .= $eol if length($out) && $out !~ /[\r\n]\z/;
        $out .= "PreferredRHI=dx11$eol";
        $wrote = 1;
    };
    while ($text =~ /([^\r\n]*)(\r\n|\n|\r|\z)/g) {
        my ($body,$end) = ($1,$2);
        last unless length($body) || length($end);
        if ($body =~ /^\s*\[([^\]]+)\]/) {
            my $section = $1;
            $append->() if $active && !$wrote;
            $active = ($section =~ /^\s*D3DRHIPreference\s*$/i);
            $saw ||= $active;
        } elsif ($active && $body =~ /^(\s*PreferredRHI\s*=\s*)([^;#]*?)(\s*(?:[;#].*)?)\z/i) {
            $body = $1.'dx11'.$3;
            $wrote = 1;
        }
        $out .= $body.$end;
    }
    if (!$saw) {
        $out .= $eol if length($out) && $out !~ /[\r\n]\z/;
        $out .= "[D3DRHIPreference]$eol";
    }
    $append->() unless $wrote;
    return $bom.($charset ? encode($charset,$out) : $out);
}
sub configure_dir {
    my ($folder) = @_;
    safe_dir($prefix,$folder);
    my $f = "$folder/GameUserSettings.ini";
    fail('Unexpected settings link. No changes made.') if -l $f;
    fail('Unexpected game settings size. Existing file kept.') if -f $f && -s $f>2_000_000;
    my $original = -f $f ? readfile($f) : '';
    my $next = dx11_ini($original);
    return 0 if $next eq $original;
    if (length($original) && !-e "$f.before-mongil-test") { atomic("$f.before-mongil-test",$original) }
    atomic($f,$next);
    return 1;
}
sub users {
    opendir(my $d,"$drive/users") or return ();
    my @names = grep { !/^(?:\.|Default|Public|All Users)/i && -d "$drive/users/$_" && !-l "$drive/users/$_" } readdir($d);
    closedir($d);
    return map { "$drive/users/$_" } @names;
}
sub app_roots {
    return ("$drive/Program Files/Netmarble","$drive/Program Files (x86)/Netmarble",
            "$drive/Netmarble", map { ("$_/AppData/Local/Programs/Netmarble","$_/AppData/Local/Netmarble") } users());
}
sub find_launcher {
    my @dirs = (app_roots(), "$drive/Program Files","$drive/Program Files (x86)",map { "$_/AppData/Local/Programs" } users());
    for my $dir (@dirs) {
        for my $f ("$dir/Netmarble Launcher/Netmarble Launcher.exe","$dir/Netmarble Launcher.exe") {
            return $f if -s $f && -f $f && !-l $f && inside($drive,$f);
        }
    }
    return '';
}
sub game_dirs {
    my @games = ("$drive/STARDIVE","$drive/Games/STARDIVE","$drive/Netmarble Game/STARDIVE",
                 map { ("$_/Netmarble Game/STARDIVE","$_/STARDIVE") } app_roots());
    return grep { -d "$_/BigCat" && !-l "$_/BigCat" && inside($drive,"$_/BigCat") } @games;
}
my %configured;
sub set_graphics {
    my ($first) = @_;
    if ($first) {
        for my $user (users()) {
            my $cfg = "$user/AppData/Local/BigCat/Saved/Config";
            next if -l "$user/AppData" || -l "$user/AppData/Local";
            for my $d ('Windows','WindowsNoEditor') {
                next if $d ne 'Windows' && !-d "$cfg/$d";
                configure_dir("$cfg/$d");
            }
        }
        good('DX11 preference prepared for the Wine profile');
    }
    for my $game (game_dirs()) {
        next if $configured{$game};
        my $cfg = "$game/BigCat/Saved/Config/Windows";
        # A freshly installed build can appear while the launcher is still downloading.
        # Never create its installation folder in advance.
        configure_dir($cfg);
        $configured{$game}=1;
        good('Found STARDIVE. DX11 preference saved in the game folder');
        atomic("$base/game-seen","1\n");
    }
}
sub is_installer {
    # Format check only, not an Authenticode trust decision. Require an x86/x64
    # Windows executable with an embedded certificate table, never HTML or a ZIP.
    my ($file) = @_;
    return 0 unless -f $file && !-l $file && -s $file >= 100_000 && -s $file <= 450_000_000;
    open my $fh,'<:raw',$file or return 0;
    my ($dos,$pe);
    return 0 unless read($fh,$dos,64)==64 && substr($dos,0,2) eq 'MZ';
    my $off = unpack('V',substr($dos,60,4));
    return 0 unless $off>=64 && $off<1048576 && seek($fh,$off,0);
    return 0 unless read($fh,$pe,200)==200 && substr($pe,0,4) eq "PE\0\0";
    my ($machine,$flags,$format) = unpack('x4vx16vv',$pe);
    return 0 if !($flags & 2) || ($flags & 0x2000);
    return 0 unless ($machine==0x14c && $format==0x10b) || ($machine==0x8664 && $format==0x20b);
    my $entry = 24 + ($format==0x20b ? 112 : 96) + 4*8;
    my ($ptr,$size) = unpack('VV',substr($pe,$entry,8));
    return 0 unless $size>=128 && $ptr>=$off+200 && $ptr+$size<=-s $file;
    return 0 unless seek($fh,$ptr,0) && read($fh,my $cert,8)==8;
    my ($length,$revision,$type) = unpack('Vvv',$cert);
    return ($type==2 && $revision==0x200 && $length>=128 && $length<=$size) ? 1 : 0;
}
sub interactive_download {
    info('Opening the official Mongil PC page. Click Download Now and select that .exe in the file picker.');
    system("$system/open",$official);
    my $chosen = small_output("$system/osascript",'-e','activate','-e',
       'POSIX path of (choose file with prompt "Choose only the official Netmarble installer you just downloaded from stardive.netmarble.com. It will run inside Wine." default location (path to downloads folder))');
    fail('No installer selected. Retry setup to try again.') unless $chosen;
    fail('Select the official Netmarble installer only.') unless basename($chosen) =~ /(?:netmarble|stardive|monster2|mongil).*\.exe\z/i && is_installer($chosen);
    return $chosen;
}
sub read_prior_setup {
    # Read before rotating reports. A match establishes continuity with the
    # last download, not publisher trust. Never follow a report symlink.
    for my $name (qw(Mongil Previous)) {
        my $log = small_file("$base/$name-Report.txt", 1048576);
        next unless $log =~ /\AMongil (?:Mac Test  0\.1\.[012]|Launcher  0\.2\.\d+)\r?\n/;
        my @hashes = $log =~ /^\d{2,}:\d{2}  Publisher installer SHA-256 ([a-f0-9]{64})\r?$/mg;
        $last_setup_hash ||= $hashes[-1] if @hashes;
    }
    # Keep only the installer fingerprint when additional graphics-only runs
    # rotate both reports. This lives outside the Wine drive.
    my $stamp = "$cache/Netmarble-Setup.sha256";
    my $saved = small_file($stamp, 128);
    if ($last_setup_hash) {
        atomic($stamp, "$last_setup_hash\n") if !present($stamp) ||
            (owned_file($stamp) && $saved ne "$last_setup_hash\n");
    } elsif ($saved =~ /\A([a-f0-9]{64})\n\z/) {
        $last_setup_hash = $1;
    }
}
sub get_installer {
    my $folder = safe_dir($prefix, "$drive/MongilCheck");
    my $local = "$folder/Netmarble_Launcher_Setup.exe";
    if (present($local)) {
        fail('Unexpected installer file or link. Nothing started.') unless owned_file($local);
        if ($last_setup_hash && is_installer($local) && digest($local) eq $last_setup_hash) {
            record("Publisher installer SHA-256 $last_setup_hash");
            good('Reusing the Netmarble installer. SHA-256 matches the previous download.');
            return $local;
        }
        caution('Could not verify the saved installer against the previous download. Downloading a new copy.');
    }
    my $dst = "$temp/netmarble.exe";
    info('Downloading the current Windows installer from Netmarble over HTTPS');
    my $reason = download($publisher,$dst,0);
    if ($reason || !is_installer($dst)) {
        caution('Automatic publisher download unavailable ('.($reason||'unexpected installer format').').');
        $dst = interactive_download();
    }
    file_copy($dst,$local);
    fail('The installer is incomplete. Nothing started.') unless is_installer($local);
    my $hash = digest($local);
    record("Publisher installer SHA-256 $hash");
    atomic("$cache/Netmarble-Setup.sha256","$hash\n");
    good('Windows installer ready');
    return $local;
}


sub start_official {
    my ($exe,$installer) = @_;
    fail('Launcher path is outside the private bottle.') unless -f $exe && inside($drive,$exe);
    local $ENV{WINEDEBUG} = '-all';
    # Wine bug 59670. Older installers can interpret the PowerShell stub's
    # unconditional success as a running copy. Let Setup use its own fallback.
    # Scope the override to the Setup process tree, never the bottle registry.
    local $ENV{WINEDLLOVERRIDES} = $ENV{WINEDLLOVERRIDES};
    if ($installer) {
        $ENV{WINEDLLOVERRIDES} .= ';powershell.exe=d';
        good('Setup compatibility mode enabled for the Wine PowerShell check');
    }
    my @args = (!$installer && $basic_ui) ? ('--disable-gpu') : ();
    record(($installer ? 'Starting publisher setup' : 'Starting installed Netmarble Launcher').(@args ? ' (basic UI)' : ''));
    # Never collect login, launcher or game output.
    return spawn(dirname($exe),'/dev/null',$wine,$exe,@args);
}
sub session {
    stage(5,'Mongil and Netmarble');
    my $exe = find_launcher();
    my $install = !$exe || $retry_setup;
    fail('Use Finish setup to install Netmarble.') if $install && !$retry_setup && $action ne '--setup';
    set_graphics(1);
    info('Existing STARDIVE files found. Check them in Netmarble before downloading the game again.') if game_dirs();
    info('Netmarble may list several games. Choose MONGIL: STAR DIVE.') if $install;
    info('Retrying Setup even though a launcher file exists.') if $install && $exe;
    if (!$install) { good('Using the installed Netmarble Launcher') }
    else { $exe = get_installer() }
    stage(6,'Open Netmarble');
    info('Finish setup and select MONGIL: STAR DIVE in the official launcher.') if $install;
    info('If offered, uncheck Run Netmarble Launcher at the end. The Mac app can open it for you.') if $install;
    info('Keep the default installation paths on C: and leave this window open.');
    info('Sign in only inside Netmarble. Choose MONGIL, then Launch Game.');
    info('If you see a security warning, stop and close the game.');
    info('Opening the official window. This can take a minute.');
    my $pid = start_official($exe,$install);
    my $since = time;
    my $waiter;
    my $launcher_seen = !$install;
    my $exit_code;
    my $count = 0;
    while (1) {
        set_graphics(0) if ++$count % 2 == 1;
        if (!$launcher_seen && find_launcher()) {
            $launcher_seen = 1;
            good('Netmarble Launcher files found');
        }
        if ($pid) {
            my $rc = waitcode($pid);
            if (defined $rc) {
                $pid = undef;
                $exit_code = $rc;
                record(($install?'Setup':'Launcher')." parent exit $rc");
                # Electron or the initial setup can hand off to another process.
                $waiter = spawn($base,'/dev/null',$server,'-w');
            }
        }
        if ($waiter && defined waitcode($waiter)) {
            $waiter = undef;
            set_graphics(0);
            my $installed = find_launcher();
            if ($install && $installed && time-$since < 900 && !$exit_code) {
                $install = 0;
                $since = time;
                info('Opening the installed Netmarble Launcher');
                $pid = start_official($installed,0);
                next;
            }
            fail("Setup ended without a launcher (exit $exit_code). Keep the default C: location and use Retry setup.") if $install && !$installed;
            fail("Setup returned code $exit_code. A launcher file exists but setup was not confirmed. Use Retry setup.") if $install && $exit_code;
            if ($exit_code || time-$since<12) {
                caution("The launcher exited (code $exit_code). Gameplay has not been verified.");
            } else { record('Bottle session closed') }
            last;
        }
        sleep 0.5;
    }
    info('Netmarble session ended.');
}
sub run {
    umask 0077;
    $|=1;
    $plain = 1;
    $action = shift(@ARGV) // '';
    return 2 unless $action =~ /\A--(?:status|setup|open|check-only|retry-setup|basic-ui|import|trash-data)\z/;
    return 2 if $action eq '--import' ? @ARGV != 1 : @ARGV > ($action eq '--setup' ? 1 : 0);
    $check_only = $action eq '--check-only';
    $basic_ui = $action eq '--basic-ui';
    $retry_setup = $action eq '--retry-setup';
    $archive = $ARGV[0] if $action eq '--setup';
    $ENV{PATH} = $path;
    local $SIG{INT} = local $SIG{TERM} = local $SIG{HUP} = sub { fail('Interrupted. Run again to resume.') };
    my $ok = eval {
        locate();
        if ($action eq '--status') { read_state() }
        elsif ($action eq '--import') { transfer($ARGV[0]) }
        elsif ($action eq '--trash-data') { trash_data() }
        else {
            prepare();
            record($check_only ? 'Graphics only' : $retry_setup ? 'Retry Netmarble Setup' : 'Start');
            preflight();
            runtime();
            graphics_check();
            if ($check_only) { good('Graphics test complete. No game or VC++ installers started.') }
            else { vc_support(); session() }
        }
        1;
    };
    if (!$ok) {
        my $err = $@ || 'Unexpected error';
        stop_task($child) if $child;
        my $reason = $err =~ /^STOP  ([^\r\n]+)/ ? $1 : 'Check the data folder, permissions and free space.';
        $reason = 'Quit Netmarble from its tray, close the game and any old test window, then retry.' if $err =~ /^Quit MONGIL/;
        $reason = 'Unexpected item at the top of the data folder. Move personal files out first.' if $err =~ /^Extra item/;
        $reason = 'Could not confirm that Wine is closed. Quit it and try again.' if $err =~ /^Could not check/;
        eval { record("STOP $phase / $reason") } if $report;
        sayline('Stopped  ',$reason);
    }
    return $ok ? 0 : 1;
}
exit run() unless caller;
1;

