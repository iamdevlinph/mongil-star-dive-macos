package MongilStorage;
use strict;
use warnings;
use 5.020;
use Cwd qw(abs_path);
use Fcntl qw(:DEFAULT :flock);
use Errno qw(ENOENT);
use Exporter 'import';
our @EXPORT_OK = qw(present owned_dir owned_file identity small_file children lock_test check_idle);
my $lsof = '/usr/sbin/lsof';
my $marker = "Mongil Mac Test / Phase 1 / 1936ca18\n";
my $busy = "Quit MONGIL and Netmarble, then close the launcher test in Terminal.\nWait a few seconds and try again. Nothing has been moved.\n";
my $unknown = "This folder does not match a known Mongil Mac Test installation.\nCheck its contents before trying again. Nothing has been moved.\n";

sub marker_text { return $marker }
sub present {
    my ($p) = @_;
    return 1 if lstat $p;
    return 0 if $! == ENOENT;
    die "Cannot inspect $p. Check permissions and retry.\n";
}
sub owned_dir { -d $_[0] && -o _ && !-l $_[0] }
sub owned_file { -f $_[0] && -o _ && (stat _)[3] == 1 && !-l $_[0] }
sub identity {
    my ($p) = @_;
    my @s = stat $p;
    die "An item changed. Reopen the uninstaller.\n" unless @s;
    return join '/', @s[0,1];
}
sub small_file {
    my ($p, $limit, $line) = @_;
    return '' unless owned_file($p) && -s _ <= $limit;
    sysopen(my $fh, $p, O_RDONLY|O_NOFOLLOW|O_NONBLOCK) or return '';
    return '' unless -f $fh && -s _ <= $limit;
    binmode $fh;
    local $/ = $line ? "\n" : undef;
    return scalar(<$fh>) // '';
}
sub children {
    my ($path) = @_;
    opendir(my $dh, $path) or die "Cannot inspect $path. Check permissions and retry.\n";
    return grep { $_ ne '.' && $_ ne '..' } readdir $dh;
}

# Only inspect the private root. Never walk drive_c, dosdevices or Wine home links.
sub lock_test {
    my ($base, $lock) = @_;
    die $unknown unless owned_dir($base);
    my $key = "$base/session.lock";
    die $unknown unless owned_file($key);
    if (!$lock) {
        sysopen($lock, $key, O_RDWR|O_NOFOLLOW|O_NONBLOCK) or die $unknown;
        flock($lock, LOCK_EX|LOCK_NB) or die $busy;
    }
    die $unknown unless identity($lock) eq identity($key);
    for my $item (children($base)) {
        my $p = "$base/$item";
        if ($item =~ /\A(?:Downloads|ShaderCache|WineHome|Temp|Bottle|Engine-1936ca18|work-[\w-]{8})\z/) {
            die $unknown unless owned_dir($p);
        } elsif ($item =~ /\A(?:\.DS_Store|session\.lock|\.mongil-mac-test|(?:Mongil|Previous)-Report\.txt|game-seen|\.mongil-[\w-]{6})\z/) {
            die $unknown unless owned_file($p);
        } else {
            die "Extra item in $base. Check the folder and move personal files out first.\nNothing has been moved.\n";
        }
    }
    my $mark = "$base/.mongil-mac-test";
    if (present($mark)) {
        die $unknown unless small_file($mark, 128) eq $marker;
    } else {
        # Version 0.1.0 predates the marker. Require its directory layout and a second signature.
        for (qw(Bottle Downloads WineHome ShaderCache)) { die $unknown unless owned_dir("$base/$_") }
        my $report = grep { small_file("$base/$_-Report.txt", 1048576, 1) eq "Mongil Mac Test  0.1.0\n" } qw(Mongil Previous);
        die $unknown unless $report || small_file("$base/Bottle/.initialized", 128) eq "1936ca18\n";
    }
    return $lock;
}

# The controller may already have closed while Wine is still running. Check only
# this engine's files and the session lock we hold as a positive control for lsof.
sub check_idle {
    my ($base) = @_;
    my $engine = "$base/Engine-1936ca18";
    my @files = ("$base/session.lock");
    for my $root ($engine, "$base/Bottle") {
        next unless -d $root;
        my @names = $root eq $engine
            ? qw(bin/wineserver bin/wine lib/wine/x86_64-unix/ntdll.so lib/wine/x86_64-unix/winemac.so)
            : qw(system.reg user.reg);
        for my $name (@names) {
            my $p = "$root/$name";
            next unless -f $p;
            my $real = abs_path($p) // '';
            die $unknown unless index($real, "$root/") == 0;
            push @files, $real;
        }
    }
    return if @files == 1 && !-d $engine;
    my $error = "Could not check whether Wine is still running. Nothing has been moved.\n";
    die $error unless -x $lsof && @files > 1;
    # lsof can exit nonzero if even one path has no open descriptor. Hold
    # read-only descriptors so a clean result includes our own PID on all paths.
    my @probes;
    for my $p (@files[1..$#files]) {
        sysopen(my $fh, $p, O_RDONLY|O_NOFOLLOW|O_NONBLOCK) or die $error;
        die $error unless -f $fh;
        push @probes, $fh;
    }
    for my $attempt (1..3) {
        open(my $ps, '-|', $lsof, '-nP', '-Fp', '--', @files) or die $error;
        my %seen;
        while (<$ps>) { $seen{$1} = 1 if /^p(\d+)/ }
        close($ps) or die $error;
        die $error unless delete $seen{$$};
        return unless keys %seen;
        sleep 1 if $attempt < 3;
    }
    die $busy;
}

1;
