"""The iOS port must leave sending, deleting and unpinning notices to the user."""
from pathlib import Path
import unittest


class ChatNoticeTests(unittest.TestCase):
    def test_no_automatic_notice_or_unpin_guard(self):
        root = Path(__file__).resolve().parents[2]
        markers = (b'AyuChatNotice', b'ayuSendChatNoticeIfNeeded', b'ayuRefusesUnpin')
        for name in ('patches/voidgram-port.patch', 'ci/required_port_sources.json'):
            data = (root / name).read_bytes()
            for marker in markers:
                with self.subTest(file=name, marker=marker):
                    self.assertEqual(data.find(marker), -1)
