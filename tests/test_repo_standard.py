"""Policy standard v2 dei dataset del repo.

Protegge i requisiti minimi concordati (mart-design §5/§9):
- ogni dataset ha descrizione, `notes.md` e `validation.fail_on_error: true`;
- ogni sorgente `type: script` dichiara `purpose` e `reason`;
- ogni mart dichiarato ha una regola con `required_columns`, `primary_key`
  e `min_rows`.
"""

from pathlib import Path

import pytest
import yaml

pytestmark = pytest.mark.policy

REPO = Path(__file__).resolve().parents[1]


def _configs() -> list[Path]:
    return sorted(
        list((REPO / "datasets").glob("*/dataset.yml"))
        + list((REPO / "compose").glob("*/dataset.yml"))
    )


@pytest.mark.parametrize("config_path", _configs(), ids=lambda p: p.parent.name)
def test_standard_dataset(config_path: Path) -> None:
    cfg = yaml.safe_load(config_path.read_text(encoding="utf-8")) or {}
    dataset = cfg.get("dataset") or {}
    assert str(dataset.get("description") or "").strip(), "dataset.description mancante"

    notes = config_path.parent / "notes.md"
    assert notes.is_file() and notes.read_text(encoding="utf-8").strip(), "notes.md mancante"

    validation = cfg.get("validation") or {}
    assert validation.get("fail_on_error") is True, "validation.fail_on_error deve essere true"

    for src in (cfg.get("raw") or {}).get("sources") or []:
        if src.get("type") != "script":
            continue
        assert str(src.get("purpose") or "").strip(), "raw.sources[].purpose mancante"
        assert str(src.get("reason") or "").strip(), "raw.sources[].reason mancante"

    mart = cfg.get("mart") or {}
    rules = (mart.get("validate") or {}).get("table_rules") or {}
    for table in mart.get("tables") or []:
        name = table.get("name")
        rule = rules.get(name) or {}
        assert rule.get("required_columns"), f"mart '{name}': required_columns mancante"
        assert rule.get("primary_key"), f"mart '{name}': primary_key mancante"
        assert isinstance(rule.get("min_rows"), int) and rule["min_rows"] > 0, (
            f"mart '{name}': min_rows mancante/non valido"
        )
