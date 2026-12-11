"""Regression against items 1, 19 and 24 of the 2023 amending decision."""

import json
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
OLD, NEW = "legislation_law_2015", "legislation_law"

class LegislationHistoryTests(unittest.TestCase):
    def test_official_amendment_endpoints(self):
        events = json.loads((ROOT / "corpus/edition_events.json").read_text(encoding="utf-8"))
        event = next(e for e in events if OLD in e["old_editions"])
        self.assertEqual((event["decided"], event["effective"]), ("2023-03-13", "2023-03-15"))
        def endpoint(pos):
            return (pos[0], pos[1], tuple(pos[3]))
        links = {(endpoint(a), endpoint(b)) for change in event["changes"]
                 for a in change["from"] for b in change["to"]}
        wanted = {((OLD, 3, ()), (NEW, n, ())) for n in (3, 4)}
        wanted |= {((OLD, 61, ()), (NEW, 65, ())), ((OLD, 72, ()), (NEW, 80, ())),
                   ((OLD, 72, ()), (NEW, 81, ())), ((OLD, 72, (1,)), (NEW, 80, ()))}
        wanted |= {((OLD, 61, (i,)), (NEW, 65, (i,))) for i in range(1, 4)}
        wanted |= {((OLD, 72, (i,)), (NEW, 81, (i-1,))) for i in range(2, 7)}
        self.assertEqual({b for a, b in links if a == (OLD, 72, (1,))}, {(NEW, 80, ())})
        self.assertTrue(wanted <= links)
        self.assertNotIn(((OLD, 65, ()), (NEW, 65, ())), links)
        additions = {endpoint(b) for c in event["changes"] if not c["from"] for b in c["to"]}
        self.assertIn((NEW, 65, (4,)), additions)
