"""Stage corpus updates and publish the manifest after the complete batch."""
from pathlib import Path
import shutil
import tempfile


def publish_batch(corpus: Path, manifest_before: bytes | None, manifest_after: bytes,
                  pending: dict[Path, bytes | dict[str, bytes]]) -> None:
    manifest = corpus / "manifest.json"
    if manifest_after != manifest_before:
        pending = {**pending, manifest: manifest_after}
    def check_manifest():
        actual = manifest.read_bytes() if manifest.exists() else None
        if actual != manifest_before:
            raise ValueError(f"{manifest}: changed while preparing the corpus batch")

    if not pending:
        check_manifest()
        return

    stage = Path(tempfile.mkdtemp(prefix=".fetch-stage-", dir=corpus))
    changes = []
    retain_stage = False
    try:
        # Prepare every output before moving any live path.
        for index, (target, payload) in enumerate(pending.items()):
            replacement = stage / f"new-{index}"
            backup = stage / f"old-{index}"
            if isinstance(payload, dict):
                replacement.mkdir()
                for name, data in payload.items():
                    (replacement / name).write_bytes(data)
            else:
                replacement.write_bytes(payload)
            changes.append((target, replacement, backup))

        check_manifest()
        applied = []
        try:
            for target, replacement, backup in changes:
                if target == manifest:
                    check_manifest()
                directory = target.is_dir()
                if not directory and target.exists():
                    shutil.copy2(target, backup)
                applied.append((target, replacement, backup, directory))
                if directory:
                    target.replace(backup)
                replacement.replace(target)
        except BaseException:
            retain_stage = True
            try:
                for target, replacement, backup, directory in reversed(applied):
                    installed = not replacement.exists()
                    if installed:
                        target.replace(replacement)
                    if (installed or directory) and backup.exists():
                        backup.replace(target)
            except (OSError, KeyboardInterrupt) as error:
                raise RuntimeError(f"Corpus rollback failed; recovery files retained at {stage}") from error
            retain_stage = False
            raise
    finally:
        if not retain_stage:
            shutil.rmtree(stage)
