"""本地与 GitHub Actions 共用的 Godot 校验脚本。

检查内容：
  1. 仓库没有误提交的缓存/导出文件（.godot/、build/、*.exe、*.pck、*.zip）
  2. Godot 版本是 4.7.2 stable
  3. 项目能完成导入（--import --quit-after）
  4. 主场景与各关卡场景能独立启动，且输出里没有 SCRIPT ERROR / Parse Error
  5. 如果仓库确实用了 Git LFS，才校验 LFS 指针完整性

用法：
    python tools/ci/validate.py --godot "C:/Path/To/Godot.exe"
    python tools/ci/validate.py --godot godot --skip-lfs
"""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
LOGS = ROOT / '.ci-logs'
ERROR = re.compile(r'(?:SCRIPT ERROR:|Parse Error:)', re.IGNORECASE)

# 独立验证启动的场景（存在才跑）
SCENES = [
    'loading',
    'opening',
    'main_menu',
    'tutorial',
    'game',
    'game_level2',
    'game_level3',
    'game_over',
]

FORBIDDEN_SUFFIX = {'.exe', '.pck', '.zip'}
FORBIDDEN_PREFIX = ('.godot/', 'build/', '备份/', '.ci-logs/')


def run(label, command, timeout=180):
    print(f'[{label}]', flush=True)
    try:
        result = subprocess.run(
            command, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            timeout=timeout, env={**os.environ, 'NO_COLOR': '1'},
        )
    except subprocess.TimeoutExpired as exc:
        LOGS.mkdir(exist_ok=True)
        (LOGS / f'{label}.log').write_bytes(exc.output or b'')
        raise RuntimeError(f'{label}: timed out after {timeout}s') from exc
    output = result.stdout.decode('utf-8', errors='replace')
    LOGS.mkdir(exist_ok=True)
    (LOGS / f'{label}.log').write_text(output, encoding='utf-8')
    print(output, flush=True)
    if result.returncode or ERROR.search(output):
        raise RuntimeError(f'{label}: exit={result.returncode}; inspect .ci-logs/{label}.log')
    return output


def check_repo_clean():
    tracked = subprocess.check_output(
        ['git', 'ls-files', '-z'], cwd=ROOT
    ).decode('utf-8').split('\0')
    bad = [
        p for p in tracked
        if p.startswith(FORBIDDEN_PREFIX) or Path(p).suffix.lower() in FORBIDDEN_SUFFIX
    ]
    if bad:
        raise RuntimeError(f'仓库里有不该提交的文件: {bad}')
    print('仓库文件检查通过')


def check_lfs():
    """仓库没有用 LFS 时直接跳过。"""
    attrs = ROOT / '.gitattributes'
    uses_lfs = attrs.is_file() and 'filter=lfs' in attrs.read_text(encoding='utf-8', errors='replace')
    if not uses_lfs:
        print('未使用 Git LFS，跳过')
        return
    try:
        manifest = json.loads(run('lfs-manifest', ['git', 'lfs', 'ls-files', '--json']))
    except RuntimeError:
        raise RuntimeError('仓库声明了 LFS，但 git lfs 不可用')
    for item in manifest.get('files', []):
        path = ROOT / item['name']
        if not path.is_file():
            raise RuntimeError(f'缺少 LFS 资源: {item["name"]}')
        with path.open('rb') as source:
            digest = hashlib.file_digest(source, 'sha256').hexdigest()
        if path.stat().st_size != item['size'] or digest != item['oid']:
            raise RuntimeError(f'LFS 指针或文件损坏: {item["name"]}')
    print(f'LFS 校验通过：{len(manifest.get("files", []))} 个文件')


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--godot', default='godot')
    parser.add_argument('--skip-lfs', action='store_true')
    args = parser.parse_args()

    LOGS.mkdir(exist_ok=True)
    check_repo_clean()
    if not args.skip_lfs:
        check_lfs()

    version = run('version', [args.godot, '--version'], 30).strip()
    if not version.startswith('4.7.2.stable.'):
        raise RuntimeError(f'需要 Godot 4.7.2 stable，当前是 {version}')

    base = [args.godot, '--headless', '--path', str(ROOT)]

    # 注意：必须用 --quit-after，--quit 会在导入途中退出
    run('import', base + ['--editor', '--import', '--quit-after', '600'], 300)

    started = 0
    for name in SCENES:
        if (ROOT / f'scenes/{name}.tscn').is_file():
            run(f'scene-{name}', base + [f'res://scenes/{name}.tscn', '--quit-after', '180'], 90)
            started += 1
    print(f'CI_OK：仓库检查、Godot {version}、导入与 {started} 个场景启动全部通过。')


if __name__ == '__main__':
    try:
        main()
    except (RuntimeError, OSError, ValueError, subprocess.SubprocessError) as exc:
        LOGS.mkdir(exist_ok=True)
        (LOGS / 'failure.log').write_text(str(exc), encoding='utf-8')
        print(f'CI_FAILED: {exc}', file=sys.stderr)
        sys.exit(1)
