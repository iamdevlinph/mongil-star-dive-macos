use strict;
use warnings;
use FindBin;
use Test::More import => [qw(is ok done_testing)];
use Encode qw(encode);
use File::Temp qw(tempdir);
require "$FindBin::RealBin/../Resources/Launcher.pl";
my $default = "[D3DRHIPreference]\r\nPreferredRHI=dx11\r\n";
is(dx11_ini(''),$default,'new configuration');
my $before = "[Screen]\r\nPreferredRHI=dx12\r\n[D3DRHIPreference]\r\n PreferredRHI = dx12 ;keep\r\n[More]\r\nMode=2";
my $after=$before;
$after =~ s/ = dx12 / = dx11 /;
for my $enc ('UTF-16LE','UTF-16BE','UTF-8') {
    my $orig=encode($enc,"\x{feff}".$before);
    my $out=encode($enc,"\x{feff}".$after);
    is(dx11_ini($orig),$out,"preserves $enc and other sections");
    is(dx11_ini($out),$out,"idempotent $enc");
}
is(dx11_ini("[A]\nfoo=bar"),"[A]\nfoo=bar\n[D3DRHIPreference]\nPreferredRHI=dx11\n",'missing section, add newline');
is(dx11_ini("[d3drhipreference]\nOther=1\n[Next]\n"),"[d3drhipreference]\nOther=1\nPreferredRHI=dx11\n[Next]\n",'absent key');
is(dx11_ini("[D3DRHIPreference]\nPreferredRHI=dx12\nPreferredRHI=dx12"),"[D3DRHIPreference]\nPreferredRHI=dx11\nPreferredRHI=dx11",'duplicate keys');
ok(!eval { dx11_ini("abc\0bad"); 1 },'unknown encoding rejected');
ok(netmarble_url('https://apis.netmarble.com/cpplauncher/view/launcher/download'),'official endpoint');
for my $bad ('https://netmarble.com.example.org/foo','https://netmarble.com@evil.org/foo','https://other.example.org/netmarble.com','http://apis.netmarble.com/foo','file:///tmp/a.exe','https://netmarble.com:8080/x',"https://netmarble.com/a\nb") {
    ok(!netmarble_url($bad),'reject unsafe or unrelated destination');
}
my $d=tempdir(CLEANUP=>1);
mkdir "$d/inside";
symlink $d, "$d/inside/out";
ok(!eval { safe_dir("$d/inside","$d/inside/out/test"); 1 },'refuse symlink escape');
ok(!-e "$d/test",'other directories untouched');
ok(!eval { safe_dir("$d/inside","$d/inside/../test"); 1 },'refuse traversal');
ok(!is_installer($ENV{PROBE}),'graphics checker is not a publisher setup');
ok(!eval { fail('stop'); 1 },'failure exits');
done_testing();
