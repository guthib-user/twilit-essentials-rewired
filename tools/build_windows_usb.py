"""Assemble a private offline Windows kit from the pinned runtime and native CI artifacts."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import struct
import zipfile

ROOT = Path(__file__).resolve().parents[1]
RUNTIME_SHA = 'ac63514eeb13cd4e9bd22be02dabee4952d1331a78f0496326bba2b577b12caf'


def digest(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('runtime', 'modules', 'profile', 'out'):
        parser.add_argument('--' + name, type=Path, required=True)
    args = parser.parse_args()
    if digest(args.runtime) != RUNTIME_SHA:
        raise ValueError('Wrong Windows x64 runtime archive')
    args.out.mkdir(parents=True, exist_ok=True)
    if any(args.out.iterdir()):
        raise ValueError('Use an empty output folder')
    payload = args.out / 'Data'
    payload.mkdir()
    archives = []
    runtime = payload / 'Dusklight.zip'
    shutil.copy2(args.runtime, runtime)
    archives.append((runtime, 'Runtime'))
    with zipfile.ZipFile(payload / 'Rewired.zip', 'w', zipfile.ZIP_DEFLATED, compresslevel=1) as out:
        # Use the verified Windows DLL and the installed package resources.
        # The local personal artwork never needs to enter the source repository.
        for name in ('controls', 'hud', 'visuals'):
            filename = f'twilit_rewired_{name}.dusk'
            module, = args.modules.rglob(filename)
            with zipfile.ZipFile(module) as compiled, zipfile.ZipFile(args.profile/'mods'/filename) as installed:
                assert json.loads(compiled.read('mod.json')) == json.loads(installed.read('mod.json'))
                dllname = 'lib/windows-amd64/mod.dll'
                dll = compiled.read(dllname)
                assert dll[:2] == b'MZ' and struct.unpack_from('<H',dll,struct.unpack_from('<I',dll,60)[0]+4)[0]==0x8664
                assert b'Rewired isolated integration driver' not in dll
                import io
                buffer = io.BytesIO()
                with zipfile.ZipFile(buffer, 'w', zipfile.ZIP_DEFLATED) as mod:
                    for member in installed.namelist():
                        if not member.startswith('lib/') and not member.endswith('/'):
                            mod.writestr(member, installed.read(member))
                    mod.writestr(dllname, dll)
                out.writestr('Profile/mods/'+filename,buffer.getvalue())
        for name in ('com.dusklight.twilit_essentials','com.dusklight.twilight_compass','com.melonspeedruns.manualjumps'):
            package = args.profile/'mods'/(name+'.dusk')
            with zipfile.ZipFile(package) as z:
                assert 'lib/windows-amd64/mod.dll' in z.namelist()
                if name.endswith('twilit_essentials'):
                    assert json.loads(z.read('mod.json'))['version']=='3.0.2'
            out.write(package,'Profile/mods/'+package.name)
        config = json.loads((args.profile/'config.json').read_text())
        seed = {k:v for k,v in config.items() if not isinstance(v,str) and k.startswith(
            ('actionBindings.', 'game.', 'video.', 'mod.com_dusklight_', 'mod.com_melonspeedruns_',
             'mod.local_twilit__rewired_', 'mod.local_kcrux_henrikoenvironments.'))}
        seed.update({'backend.wasPresetChosen':True, 'backend.graphicsBackend':'auto',
                     'mod.local_twilit__rewired_controls.modern-controls':True,
                     'mod.local_twilit__rewired_visuals.preset':0})
        out.writestr('Profile/config.json',json.dumps(seed,indent=2))
        out.write(args.profile/'Generic X-Box pad_3537_1098.controller','Controls/modern.controller')
        out.write(args.profile/'keyboard_bindings.dat','Profile/keyboard_bindings.dat')
        for name in ('Play.ps1','Controller.cs'):
            out.write(ROOT/'deploy/windows'/name,name)
    archives.append((payload/'Rewired.zip','.'))
    # Keep each archive below the FAT32 file limit and retain texture precedence.
    chunk = None
    try:
        size = 0
        num = 0
        for source, prefix in [(args.profile/'texture_replacements','Profile/texture_replacements'),(
                args.profile/'mods/kcrux-henriko-environments','Profile/mods/kcrux-henriko-environments')]:
            for path in sorted(source.rglob('*')):
                if not path.is_file() or (path.suffix.lower() not in ('.dds','.png') and path.name!='mod.json'):
                    continue
                length = path.stat().st_size
                if chunk is None or size + length > 900*1024*1024:
                    if chunk: chunk.close()
                    num += 1
                    file = payload/f'Graphics-{num:02d}.zip'
                    chunk = zipfile.ZipFile(file,'w',zipfile.ZIP_DEFLATED,compresslevel=1)
                    archives.append((file,'.'))
                    size = 0
                chunk.write(path,prefix+'/'+path.relative_to(source).as_posix())
                size += length
    finally:
        if chunk: chunk.close()
    manifest=[]
    for path, target in archives:
        with zipfile.ZipFile(path) as z:
            manifest.append({'file':path.name,'target':target,'sha256':digest(path),
                             'bytes':sum(e.file_size for e in z.infolist())})
    (payload/'kit.json').write_text(json.dumps(manifest,indent=2))
    for name in ('Install Rewired.cmd','Install.ps1','Start here.txt'):
        source=ROOT/'deploy/windows'/name
        dest=(payload if name=='Install.ps1' else args.out)/name
        dest.write_bytes(source.read_text().replace('\n','\r\n').encode('utf-8'))
    print(args.out)


if __name__ == '__main__':
    main()
