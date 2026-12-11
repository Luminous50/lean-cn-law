import unittest

from norm_sources import CorpusIndex, Position, Rejection


class ShanghaiEnterprisePensionNoticeTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.index = CorpusIndex()
        cls.corpus = "shanghai_enterprise_pension_notice"
        cls.digest = cls.index.meta[cls.corpus]["sha256"]

    def position(self, section):
        return Position(self.corpus, self.digest, 0, 0, (section,))

    def test_notice_sections_keep_original_labels_and_continuations(self):
        (body,) = self.index.parsed[self.corpus].values()
        self.assertEqual(body.article_no, 0)
        self.assertEqual([p.text[:2] for p in body.paragraphs], ["一、", "二、", "三、", "四、", "五、"])
        third = self.position(3)
        self.index.check_quote(third, "两者相加计发", 20260816)
        self.index.check_quote(third, "根据补缴后的情况对应确定", 20260816)
        self.index.check_quote(self.position(4), "分别见分进角", 20260816)
        with self.assertRaisesRegex(Rejection, "quote_mismatch"):
            self.index.check_quote(third, "分别见分进角", 20260816)

    def test_notice_window_covers_last_day_but_not_next_day(self):
        third = self.position(3)
        for day in (20260816, 20310815):
            self.assertEqual(self.index.evidence(third, day, "source"), "edition")
        for day, why in ((20260815, "not_yet_effective"), (20310816, "no_longer_effective")):
            with self.assertRaisesRegex(Rejection, why):
                self.index.evidence(third, day, "source")
        self.assertEqual(self.index.windows[(self.corpus, 0, 0, 0, ())],
                         (20260816, (20310816, "expired")))
