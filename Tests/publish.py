"""Exercise release checks against a disposable, offline CLI stand-in."""
from pathlib import Path
import os, tempfile, shutil, hashlib, subprocess, unittest

root = Path(__file__).resolve().parents[1]
repo = 'iamdevlinph/mongil-star-dive-macos'
commit = 'c'*40
fake = r'''
import sys, os
from pathlib import Path
a=sys.argv[1:]
command=Path(sys.argv[0]).name
sha=os.environ['GITHUB_SHA']
mode=os.environ['CASE']
with open('trace','a') as f: print(command,*a,file=f)
if command=='git':
    print(sha)
elif command in ['xcrun','spctl']:
    if mode=='rejected': sys.exit(1)
elif command=='gh':
    route=next((s.split('?',1)[0] for s in a if s.startswith('repos/')),'')
    if a[:2]==['release','create']:
        assert '--draft' in a and a[a.index('--target')+1]==sha
        Path('draft').touch()
    elif '-X' in a:
        assert 'draft=false' in a and route.endswith('/releases/12')
        Path('published').touch()
    elif 'assets/' in route:
        name={'44':'Mongil-Launcher-0.2.0.dmg','45':'SHA256SUMS','46':'Mongil-Launcher-0.2.0.zip','47':'appcast.xml'}[route.split('/')[-1]]
        sys.stdout.buffer.write(b'bad' if mode=='corrupt' or (mode=='bad-feed' and name=='appcast.xml') else (Path('dist')/name).read_bytes())
    elif route.endswith('/assets'):
        print(44 if '.dmg' in a[-1] else 46 if '.zip' in a[-1] else 47 if '.xml' in a[-1] else 45)
    elif route.endswith('/releases'):
        if mode=='duplicate': print('v0.2.0')
        elif Path('draft').exists(): print(12)
    elif '/git/matching-refs/' in route:
        if mode=='tag': print('refs/tags/v0.2.0')
    elif '/git/ref/' in route or '/commits/' in route:
        print('stale' if mode=='stale' else sha)
    elif '/releases/tags/' in route:
        print('false')
    elif route=='repos/iamdevlinph/mongil-star-dive-macos':
        info={'id':99 if mode=='wrong-id' else 1514564501,'private':mode!='public'}
        print(info[a[-1].lstrip('.')])
    else: sys.exit(2)
'''

class Release(unittest.TestCase):
    def simulate(self, case):
        with tempfile.TemporaryDirectory() as folder:
            p=Path(folder)
            for d in ('dist','docs','scripts','bin'): (p/d).mkdir()
            (p/'VERSION').write_text('0.2.0\n')
            (p/'docs/v0.2.0.md').write_text('Test release')
            shutil.copyfile(root/'scripts/publish.sh', p/'scripts/publish.sh')
            image='Mongil-Launcher-0.2.0.dmg'
            sums=[]
            for filename in [image, image.replace('.dmg','.zip'), 'appcast.xml']:
                body=filename.encode()
                (p/'dist'/filename).write_bytes(body)
                sums.append(hashlib.sha256(body).hexdigest()+'  '+filename+'\n')
            (p/'dist/SHA256SUMS').write_text(''.join(sums))
            if case=='missing-feed': (p/'dist/appcast.xml').unlink()
            for command in ('gh','git','xcrun','spctl'):
                f=p/'bin'/command
                f.write_text('#!/usr/bin/python3\n'+fake)
                f.chmod(0o755)
            env=dict(PATH=str(p/'bin')+':/usr/bin:/bin', CASE=case, GITHUB_SHA=commit,
                     GITHUB_ACTIONS='true', GITHUB_REPOSITORY=repo, GITHUB_REF='refs/heads/main',
                     GITHUB_EVENT_NAME='workflow_dispatch' if case=='public' else 'push',
                     GITHUB_ACTOR='iamdevlinph', GITHUB_TRIGGERING_ACTOR='iamdevlinph', RUNNER_ENVIRONMENT='github-hosted')
            overrides={
                'fork':('GITHUB_REPOSITORY','other/mongil-star-dive-macos'),
                'branch':('GITHUB_REF','refs/heads/test'),
                'actor':('GITHUB_ACTOR','other'),
                'retry':('GITHUB_TRIGGERING_ACTOR','other'),
                'pr':('GITHUB_EVENT_NAME','pull_request'),
                'runner':('RUNNER_ENVIRONMENT','self-hosted')
            }
            if case in overrides:
                key,value=overrides[case]
                env[key]=value
            result=subprocess.run(['/bin/bash','scripts/publish.sh','--publish'],cwd=p,env=env,capture_output=True)
            self.assertEqual(result.returncode==0,case in ('ok','public'),result.stderr)
            self.assertEqual((p/'draft').exists(),case in ('ok','public','corrupt','bad-feed'))
            self.assertEqual((p/'published').exists(),case in ('ok','public'))

    def test_checksums(self): self.simulate('corrupt')
    def test_stale_commit(self): self.simulate('stale')
    def test_public(self): self.simulate('public')
    def test_untrusted_targets(self):
        for case in ['fork','branch','wrong-id','actor','retry','pr','runner']:
            with self.subTest(case=case): self.simulate(case)
    def test_duplicated_draft(self): self.simulate('duplicate')
    def test_existing_tag(self): self.simulate('tag')
    def test_gatekeeper(self): self.simulate('rejected')
    def test_corrupt_feed(self): self.simulate('bad-feed')
    def test_missing_feed(self): self.simulate('missing-feed')
    def test_verified(self): self.simulate('ok')

if __name__=='__main__':
    unittest.main()
