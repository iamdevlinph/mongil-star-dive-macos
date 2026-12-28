"""Offline integration harness. Runs only against disposable simulated installations on Linux.
Does not require Mac hardware. No production code supports an OS override or mock endpoint.
"""
from pathlib import Path
import tempfile, shutil, subprocess, os, sys, hashlib, struct, tarfile, unittest, fcntl, json


project = Path(__file__).resolve().parents[1]
APP = 'Mongil Launcher'

def tool(p, code):
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text('#!/usr/bin/python3\nfrom pathlib import Path\nimport os, sys, shutil, time\n'+code)
    p.chmod(0o755)

def digest(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

def make_archive(root, target):
    with tarfile.open(target, 'w:xz' if target.suffix=='.xz' else 'w:gz') as t:
        t.add(root, root.name)

def installer():
    # Inert, non-executable fixture with a synthetic header and table. Used for format checks only.
    b=bytearray(110000)
    b[:2]=b'MZ'
    struct.pack_into('<I',b,60,256)
    b[256:260]=b'PE\0\0'
    struct.pack_into('<H',b,260,0x14c)
    struct.pack_into('<HH',b,256+22,2,0x10b)
    struct.pack_into('<II',b,256+24+96+32,100000,10000)
    struct.pack_into('<IHH',b,100000,10000,0x200,2)
    return b

wine = r'''
p=Path(os.environ['WINEPREFIX'])
assert p.parent.name=='Mongil Launcher' and p.name=='Bottle'
assert Path.home()==p.parent/'WineHome'
assert Path(os.environ['TMPDIR'])==p.parent/'Temp'
assert Path(os.environ['XDG_CACHE_HOME'])==p.parent/'WineHome/.cache'
if not sys.argv[1].endswith('.exe') or sys.argv[1].endswith('GraphicsCheck.exe'):
    assert Path.cwd()==p.parent/'Temp'
assert 'UNRELATED_TEST_SECRET' not in os.environ
assert os.environ.get('WINEARCH')=='win64'
assert 'BAD_WINE_SETTING' not in os.environ.get('WINEDLLOVERRIDES','')
assert 'DXVK_CONFIG_FILE' not in os.environ
d=p/'drive_c'
files=d/'Program Files'/'Netmarble'
exe=files/'Netmarble Launcher'/'Netmarble Launcher.exe'
game=files/'Netmarble Game'/'STARDIVE'/'BigCat'
a=sys.argv[1:]
with (p/'calls').open('a') as f:
    f.write(repr(a)+'\n')
overrides=os.environ.get('WINEDLLOVERRIDES','').split(';')
assert 'winemenubuilder.exe=d' in overrides
if a[0].endswith('Setup.exe'):
    assert any(s.startswith('msvcp140,') for s in overrides)
    if 'powershell.exe=d' not in overrides:
        # Model a false "still running" result in the old launcher. Leave a
        # partial file as an installer might do on a failed repair.
        exe.parent.mkdir(parents=True,exist_ok=True)
        exe.write_text('partial')
        sys.exit(2)
    (p/'setup-override').write_text(';'.join(overrides))
else:
    assert not any('powershell' in s for s in overrides)
if a[0]=='--version':
    print('wine-12.0-rc3')
elif a[0]=='wineboot':
    (p/'system.reg').touch()
    for folder in ['windows/system32','windows/syswow64','users/dev user/AppData/Local']:
        (d/folder).mkdir(parents=True,exist_ok=True)
elif a[0]=='winecfg':
    if a[1:]==['-v']:
        print((p/'os-mode').read_text() if (p/'os-mode').exists() else 'win11')
    else:
        assert a[1:]==['-v','win10']
        (p/'os-mode').write_text('win10')
elif a[0].endswith('GraphicsCheck.exe'):
    for folder in ['windows/system32','windows/syswow64']:
        assert (d/folder/'winemetal.dll').is_file()
    sys.exit(int(os.getenv('CHECK','73')))
elif a[0]=='reg':
    name=a[2].split('\\')[-1]
    assert name in ('x64','x86')
    if (p/'reg-error').exists(): sys.exit(99)
    if (p/('installed.'+name)).exists():
        print('  Installed  REG_DWORD     0x1\r')
    else:
        sys.exit(1)
elif 'VC_redist' in a[0]:
    assert a[1:]==['/install','/passive','/norestart']
    if os.getenv('FAIL_VC'): sys.exit(99)
    (p/('installed.'+a[0].split('.')[-2])).touch()
elif a[0].endswith('Setup.exe'):
    if os.getenv('CANCEL'): sys.exit(1)
    exe.parent.mkdir(parents=True,exist_ok=True)
    exe.write_text('netmarble')
elif a[0].endswith('Netmarble Launcher.exe'):
    assert Path.cwd()==exe.parent
    assert exe.read_text()=='netmarble'
    game.mkdir(parents=True,exist_ok=True)
    print('dummy-private-token@private.test',file=sys.stderr)
    time.sleep(.4 if not os.getenv('SLOW') else 2)
else:
    sys.exit(90)
'''

curl=r'''
args=sys.argv[1:]
url=args[args.index('--url')+1]
dest=Path(args[args.index('--output')+1])
assert args[0]=='-q' and args[args.index('--proto')+1]=='=https'
fixtures=Path(os.environ['FIX'])
with (fixtures/'requests').open('a') as f: f.write(url+'\n')
if os.environ.get('NO_NET'): sys.exit(1)
if 'apis.netmarble.com' in url:
    assert '--location' not in args
    print('302\nhttps://'+os.getenv('CDN','sg.example.netmarble.com')+'/setup.exe')
elif 'netmarble.com' in url:
    if os.getenv('HTML'): dest.write_text('<html>')
    else: shutil.copyfile(fixtures/'net.exe',dest)
    print('200\n')
else:
    assert '--location' in args
    name=dest.name.removesuffix('.part')
    shutil.copyfile(fixtures/name,dest)
    if os.getenv('BAD_HASH') and 'VC_redist' in name: dest.write_bytes(b'incomplete')
    if os.getenv('SLOW_DL') and 'runtime-' in name: time.sleep(.65)
    print('200\n')
'''

class Fixture(unittest.TestCase):
    def setUp(self):
        self.sandbox=tempfile.TemporaryDirectory()
        self.addCleanup(self.sandbox.cleanup)
        self.t=Path(self.sandbox.name)
        self.h=self.t/"User's mac 한글"
        self.h.mkdir()
        self.a=self.h/'Mac test folder'
        shutil.copytree(project/'Resources',self.a/'Resources')
        shutil.copyfile(os.environ['PROBE'],self.a/'Resources/GraphicsCheck.exe')
        self.root=self.h/'Library'/'Application Support'/APP
        self.root.parent.mkdir(parents=True)
        self.p=self.root/'Bottle'
        self.cfg=self.p/'drive_c/Program Files/Netmarble/Netmarble Game/STARDIVE/BigCat/Saved/Config/Windows/GameUserSettings.ini'
        self.report=self.root/'Mongil-Report.txt'
        self.f=self.t/'fixtures'
        self.f.mkdir()
        wdir=self.t/'local-wine-12.0-rc3-dxmt-0.81-1936ca18'
        r=wdir
        tool(r/'bin/wine',wine)
        tool(r/'bin/wineserver','if os.getenv("BUSY"): time.sleep(9)')
        for arch in ['x86_64-windows','i386-windows','x86_64-unix']:
            (r/'lib/wine'/arch).mkdir(parents=True)
            for module in (['winemetal.so','winemac.so'] if arch.endswith('unix') else ['d3d11.dll','dxgi.dll','winemetal.dll','d3d10core.dll']):
                (r/'lib/wine'/arch/module).write_text('dxmt-'+arch)
        make_archive(wdir,self.f/'runtime-1936ca18.tar.xz')
        for a in ['x64','x86']: (self.f/f'VC_redist.{a}.exe').write_bytes(b'fixture'+a.encode())
        (self.f/'net.exe').write_bytes(installer())
        self.tools=self.t/'mocktools'
        for name,cmd in [('arch','sys.exit(1 if os.getenv("NO_ROSETTA") else 0)'),('sw_vers','print(os.getenv("OSVER","15.8.2"))'),
                         ('sysctl','print("Apple M3 Pro" if sys.argv[-1].startswith("mach") else "1")'),
                         ('df','print("/dev/disk6 100000000 18000000 82000000 18% /")'),
                         ('open','pass'),('curl',curl),('osascript','print(os.getenv("PICK",""))'),
                         ('trash', """assert sys.argv[1]=='-s'
base=Path.home()/'Library/Application Support/Mongil Launcher'
assert Path(sys.argv[2])==base
if os.environ.get('REFUSE'): sys.exit(1)
base.rename(Path.home()/'Trash')""")]:
            tool(self.tools/name,cmd)
        (self.tools/'tar').symlink_to('/usr/bin/tar')
        self.instrument(self.a)

    def instrument(self, kit):
        script=kit/'Resources/Launcher.pl'
        content=script.read_text()
        import re
        content,n=re.subn(r"(my \$installer_sha = ')[a-f0-9]{64}",lambda m:m.group(1)+digest(self.f/'net.exe'),content)
        self.assertEqual(n,1)
        for filename in ['runtime-1936ca18.tar.xz','VC_redist.x86.exe','VC_redist.x64.exe']:
            pattern="('"+re.escape(filename)+"',\\s*'[^']+',\\s*')[a-f0-9]{64}"
            content,n=re.subn(pattern,lambda m:m.group(1)+digest(self.f/filename),content)
            self.assertEqual(n,1)
        content=content.replace("$^O eq 'darwin'","1").replace('if $> == 0','if 0')
        content=content.replace("my $system = '/usr/bin';",f"my $system = '{self.tools}';")
        for cmd in ('/bin/df','/usr/sbin/softwareupdate','/usr/sbin/sysctl'):
            content=content.replace("'"+cmd+"'","'"+str(self.tools/Path(cmd).name)+"'")
        content=content.replace('qw(USER LOGNAME', 'qw(BUSY SLOW CANCEL FAIL_VC CHECK USER LOGNAME')
        content=content.replace('sleep 0.14','sleep 0.02').replace('sleep 0.5','sleep 0.05')
        script.write_text(content)
        module=kit/'Resources/MongilStorage.pm'
        if module.exists():
            module.write_text(module.read_text().replace('/usr/sbin/lsof','/usr/bin/lsof').replace('sleep 1 if','sleep 0 if'))
    def launch(self,*args,rc=0,**kw):
        if not args:
            args=('--setup',)
        env=dict(os.environ,HOME=str(self.h),FIX=str(self.f),WINEPREFIX='/not-real',
                 UNRELATED_TEST_SECRET='not-for-wine', DXVK_CONFIG_FILE='/private/value',WINEDLLOVERRIDES='BAD_WINE_SETTING',**kw)
        res=subprocess.run(['/usr/bin/perl',self.a/'Resources/Launcher.pl',*args],env=env,stdin=subprocess.DEVNULL,
                       stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=25)
        out=res.stdout.decode()
        self.assertEqual(res.returncode,rc,out)
        self.assertNotIn('dummy-private-token',out)
        self.assertNotIn('uninitialized',out)
        if self.report.exists():
            log=self.report.read_text()
            self.assertNotIn('dummy-private-token',log)
            self.assertNotIn('User',log)
            self.assertNotIn(self.sandbox.name,log)
        return out
    def test_normal(self):
        (self.h/'.wine').mkdir()
        (self.h/'.wine/user.reg').write_text('unchanged')
        progress=self.launch(SLOW_DL='1')
        for item in ('wine','x86','x64','netmarble'):
            events=[l.split('\t')[2] for l in progress.splitlines() if l.startswith('@download\t'+item+'\t')]
            self.assertEqual(events[0],'downloading')
            self.assertEqual(events[-2:],['checking','downloaded'])
        self.assertRegex(progress,r'@download\twine\tdownloading\t[1-9]\d*')
        self.assertNotIn('@download',self.report.read_text())
        self.assertTrue(self.cfg.exists(),self.report.read_text())
        self.assertIn('PreferredRHI=dx11',self.cfg.read_text())
        prev='[D3DRHIPreference]\nPreferredRHI=dx12\n[Others]\nHair=1'
        self.cfg.write_text(prev)
        out=self.launch('--basic-ui', NO_NET='1')
        self.assertIn('already registered',out)
        self.assertIn('installed Netmarble',out)
        self.assertEqual(self.cfg.read_text(),prev.replace('dx12','dx11'))
        self.assertEqual(Path(str(self.cfg)+'.before-mongil-launcher').read_text(),prev)
        self.assertIn('--disable-gpu',(self.p/'calls').read_text())
        self.assertEqual((self.p/'calls').read_text().count('Setup.exe'),1)
        self.assertEqual((self.h/'.wine/user.reg').read_text(),'unchanged')
        self.assertIn('game',self.launch('--status'))
        requests=(self.f/'requests').read_text().splitlines()
        self.assertEqual(len(requests),5)
        self.assertTrue(requests[0].startswith('https://github.com/Radikahn/brokeMyArm/releases/download/engine-wine-12.0-rc3-dxmt-0.81-1936ca18/'))
        for item in ('wine','x86','x64','netmarble'):
            self.assertIn('@download\t'+item+'\tinstalled\t0',out)
        self.assertNotIn('\tdownloading\t',out)
    def test_graphics_only(self):
        self.launch()
        requests=(self.f/'requests').read_bytes()
        self.assertIn('Graphics test complete',self.launch('--check-only',NO_NET='1'))
        self.assertEqual((self.f/'requests').read_bytes(),requests)
    def test_probe_failure(self):
        self.assertIn('WineMetal did not load',self.launch(CHECK='43',rc=1))
        self.assertEqual(len((self.f/'requests').read_text().splitlines()),1)
        self.assertIn('No verified graphics result',self.launch(CHECK='0',rc=1))
    def test_download_failure(self):
        self.assertIn('checksum mismatch',self.launch(BAD_HASH='1',rc=1))
        self.assertFalse((self.p/'installed.x86').exists())
        self.assertIn('network or server',self.launch(NO_NET='1',rc=1))
        self.assertIn('Graphics test complete',self.launch('--check-only'))
    def test_bad_redirect(self):
        self.assertIn('unrecognized publisher',self.launch(CDN='netmarble.com.invalid',rc=1))
        self.assertNotIn('netmarble.com.invalid',(self.f/'requests').read_text())
        self.assertNotIn('Setup.exe',(self.p/'calls').read_text())
    def test_html(self):
        self.assertIn('unexpected installer format',self.launch(HTML='1',rc=1))
        self.assertNotIn('Setup.exe',(self.p/'calls').read_text())
    def test_manual_installer(self):
        picked=self.h/'Netmarble_Installer_Monster2.exe'
        shutil.copyfile(self.f/'net.exe',picked)
        self.assertIn('Windows installer ready',self.launch(HTML='1',PICK=str(picked)))
    def test_netmarble_checksum(self):
        src=self.f/'net.exe'
        src.write_bytes(src.read_bytes()+b'valid format but unapproved bytes')
        output=self.launch(rc=1)
        self.assertIn('Netmarble installer checksum mismatch',output)
        self.assertIn('@download\tnetmarble\tfailed',output)
        self.assertNotIn('Setup.exe',(self.p/'calls').read_text())
        picked=self.h/'Netmarble_Installer_Monster2.exe'
        shutil.copyfile(src,picked)
        self.assertIn('checksum mismatch',self.launch(HTML='1',PICK=str(picked),rc=1))
        self.assertNotIn('Setup.exe',(self.p/'calls').read_text())
    def test_reject_modified_cache(self):
        self.launch(CANCEL='1',rc=1)
        cached=self.p/'drive_c/MongilCheck/Netmarble_Launcher_Setup.exe'
        cached.write_bytes(cached.read_bytes()+b'changed')
        self.report.write_text('Mongil Launcher  0.4.0\n00:00  Publisher installer SHA-256 '+digest(cached)+'\n')
        self.assertIn('Could not verify the saved installer',self.launch(NO_NET='1',rc=1))
        self.assertEqual((self.p/'calls').read_text().count('Setup.exe'),1)
        self.assertIn('Windows installer ready',self.launch())
        self.assertEqual(digest(cached),digest(self.f/'net.exe'))
    def test_macos(self):
        self.assertIn('macOS 15',self.launch(OSVER='13.1',rc=1))
        self.assertIn('Rosetta is required',self.launch(NO_ROSETTA='1',rc=1))
        self.assertFalse((self.f/'requests').exists())
    def test_user_cancel(self):
        self.assertIn('Setup ended without a launcher',self.launch(CANCEL='1',rc=1))
    def test_vc_failure(self):
        self.assertIn('could not be confirmed',self.launch(FAIL_VC='1',rc=1))
        self.assertNotIn('apis.netmarble.com',(self.f/'requests').read_text())
    def test_invisible_window(self):
        self.assertIn('no successful window presentation',self.launch(CHECK='47',rc=1))
        self.assertFalse((self.p/'installed.x86').exists())
    def test_corrupt_runtime(self):
        self.launch()
        (self.root/'Engine-1936ca18/lib/wine/x86_64-unix/winemac.so').unlink()
        self.assertIn('runtime is incomplete',self.launch('--check-only',rc=1))
    def test_altered_probe(self):
        (self.a/'Resources/GraphicsCheck.exe').write_bytes(b'broken')
        self.assertIn('changed graphics checker',self.launch(rc=1))
        self.assertFalse((self.f/'requests').exists())

    def test_read_only_status(self):
        self.assertEqual(json.loads(self.launch('--status'))['state'],'empty')
        for flag in ('--open','--basic-ui','--retry-setup','--check-only','--trash-data'):
            self.launch(flag,rc=1)
        self.launch('--trash-data',self.h,rc=2)
        self.launch('--setup',self.f/'runtime-1936ca18.tar.xz',rc=2)
        self.assertFalse(self.root.exists())
        self.assertFalse((self.f/'requests').exists())

    def test_resumed_cancelled_setup(self):
        self.launch(CANCEL='1',rc=1)
        self.assertEqual(json.loads(self.launch('--status'))['state'],'partial')
        self.launch('--open',rc=1)
        self.assertIn('approved installer',self.launch('--setup',NO_NET='1'))
        self.launch('--open',NO_NET='1')
        self.assertEqual((self.p/'calls').read_text().count('Setup.exe'),2)
        self.assertIn('approved installer',self.launch('--retry-setup',NO_NET='1'))
        self.assertEqual((self.p/'calls').read_text().count('wineboot'),1)

    def test_bad_archive(self):
        wine=self.f/'runtime-1936ca18.tar.xz'
        good=wine.read_bytes()
        wine.write_bytes(b'broken')
        out=self.launch(rc=1)
        self.assertIn('checksum mismatch',out)
        self.assertIn('@download\twine\tfailed',out)
        self.assertNotIn('\tdownloaded\t',out)
        self.assertFalse((self.p/'calls').exists())
        self.assertFalse((self.root/'Engine-1936ca18').exists())
        self.assertEqual(json.loads(self.launch('--status'))['state'],'partial')
        wine.write_bytes(good)
        self.assertIn('@download\twine\tdownloaded',self.launch())

    def test_offline_and_resume(self):
        out=self.launch(NO_NET='1',rc=1)
        self.assertIn('@download\twine\tfailed',out)
        self.assertIn('network or server error',out)
        self.assertEqual(json.loads(self.launch('--status'))['engine'],0)
        self.launch('--check-only',rc=1)
        self.assertEqual(len((self.f/'requests').read_text().splitlines()),1)
        target=self.root/'Downloads/runtime-1936ca18.tar.xz'
        target.symlink_to(self.f/'runtime-1936ca18.tar.xz')
        self.assertIn('Unexpected cache',self.launch(rc=1))
        target.unlink()
        shutil.copy(self.f/target.name,target)
        self.assertIn('@download\twine\tcached',self.launch())
        self.assertFalse(target.exists())

    def test_clean_setup_ignores_other_profiles(self):
        other=self.h/'Downloads/Another Game/Bottle'
        other.mkdir(parents=True)
        save=other/'settings.ini'
        save.write_text('keep me')
        self.assertEqual(json.loads(self.launch('--status'))['state'],'empty')
        self.launch('--setup',other,rc=2)
        self.assertFalse(self.root.exists())
        self.launch()
        self.assertTrue((self.root/'.mongil-launcher').exists())
        self.assertEqual(json.loads(self.launch('--status'))['state'],'game')
        requests=(self.f/'requests').read_bytes()
        self.launch('--open',NO_NET='1')
        self.assertEqual(requests,(self.f/'requests').read_bytes())
        for task in ('wineboot','Setup.exe','VC_redist.x86.exe','VC_redist.x64.exe'):
            self.assertEqual((self.p/'calls').read_text().count(task),1,task)
        self.launch('--trash-data')
        self.assertEqual(save.read_text(),'keep me')

    def test_existing_managed_root_stays_accessible(self):
        self.launch()
        marker=self.root/'.mongil-launcher'
        marker.unlink()
        (self.root/'.mongil-mac-test').write_text('Mongil Mac Test / Phase 1 / 1936ca18\n')
        self.assertEqual(json.loads(self.launch('--status'))['state'],'game')
        with (self.root/'session.lock').open() as f:
            fcntl.flock(f,fcntl.LOCK_EX|fcntl.LOCK_NB)
            self.assertIn('Quit Netmarble',self.launch('--trash-data',rc=1))
        self.assertTrue(self.cfg.exists())
        self.launch('--trash-data')
        self.assertFalse(self.root.exists())

    def test_reset_after_removal(self):
        self.launch()
        self.launch('--trash-data')
        self.assertEqual(json.loads(self.launch('--status'))['state'],'empty')
        self.launch()
        self.assertEqual(json.loads(self.launch('--status'))['state'],'game')
        self.assertEqual((self.p/'calls').read_text().count('wineboot'),1)
        self.assertTrue((self.h/'Trash'/self.cfg.relative_to(self.root)).exists())

    def test_unsafe_roots(self):
        self.root.symlink_to(self.f)
        for flag in ('--open','--trash-data','--setup'):
            self.launch(flag,rc=1)
        self.assertFalse((self.f/'session.lock').exists())
        self.root.unlink()
        self.launch()
        (self.root/'notes').touch()
        self.launch('--trash-data',rc=1)
        (self.root/'notes').unlink()
        (self.root/'.mongil-launcher').write_text('bad')
        self.launch('--trash-data',rc=1)
        self.assertTrue(self.cfg.exists())

    def test_recoverable_uninstall(self):
        self.launch()
        (self.p/'dosdevices').mkdir()
        (self.p/'dosdevices/z:').symlink_to('/')
        with (self.p/'system.reg').open():
            self.assertIn('Quit Netmarble',self.launch('--trash-data',rc=1))
        self.launch('--trash-data',REFUSE='1',rc=1)
        self.assertTrue(self.cfg.exists())
        self.launch('--trash-data')
        self.assertFalse(self.root.exists())
        self.assertTrue((self.h/'Trash'/self.cfg.relative_to(self.root)).exists())
        self.assertTrue((self.h/'Trash/Bottle/dosdevices/z:').is_symlink())
        self.launch('--trash-data',rc=1)

if __name__=='__main__':
    unittest.main()
