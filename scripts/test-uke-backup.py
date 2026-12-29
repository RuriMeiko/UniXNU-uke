"""Offline tests using the core's synthetic GPT, no USB required."""
import hashlib
from importlib.util import module_from_spec, spec_from_file_location
from pathlib import Path
import tempfile
import unittest
from unittest.mock import Mock, patch

spec = spec_from_file_location('backup', Path(__file__).with_name('uke-backup.py'))
backup = module_from_spec(spec)
spec.loader.exec_module(backup)
from test_dual_sys import fixture


class BackupTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.dest = Path(tmp.name) / 'new'
        self.device = Mock()
        self.device.shell.side_effect = self.shell
        self.device.run.side_effect = self.read
        self.data = b'fake'
        self.names = backup.REQUIRED + ('fsg', 'userdata')
        self.product = 'uke'

    def shell(self, cmd):
        if cmd == 'id -u':
            return '2000'
        if cmd == 'getprop ro.product.device':
            return self.product
        if cmd.startswith('getprop '):
            return ''
        if cmd == 'ls -1 /dev/block/by-name':
            return '\n'.join(self.names)
        if cmd.startswith('blockdev --getsize64 '):
            return '4'
        if cmd.startswith('sha256sum '):
            return hashlib.sha256(b'fake').hexdigest()
        self.fail(cmd)

    def read(self, action, command, stdout):
        self.assertEqual(action, 'exec-out')
        self.assertIn(command, ['cat /dev/block/by-name/' + p for p in backup.REQUIRED + ('fsg',)])
        stdout.write(self.data)

    def save(self):
        with patch.object(backup, 'identity', return_value={}), patch.object(backup, 'snapshot', return_value=fixture()):
            backup.backup(self.device, self.dest)

    def test_valid_copy(self):
        self.save()
        self.assertFalse((self.dest / 'INCOMPLETE').exists())
        self.assertEqual((self.dest / 'gpt-primary.before').stat().st_size, 6 * 4096)
        self.assertEqual((self.dest / 'gpt-backup.before').stat().st_size, 5 * 4096)
        for line in (self.dest / 'SHA256SUMS').read_text().splitlines():
            digest, name = line.split()
            self.assertEqual(backup.digest(self.dest / name), digest)
        self.assertTrue((self.dest / 'fsg.img').exists())
        self.assertFalse((self.dest / 'userdata.img').exists())
        with self.assertRaises(FileExistsError):
            self.save()

    def test_read_failure(self):
        for data in (b'bad', b'fake!', b'xxxx'):
            self.dest = self.dest.with_name(data.hex())
            self.data = data
            with self.assertRaises(ValueError):
                self.save()
            self.assertTrue((self.dest / 'INCOMPLETE').exists())
            self.assertFalse((self.dest / 'SHA256SUMS').exists())

    def test_missing_persist(self):
        self.names = backup.REQUIRED[1:]
        with self.assertRaisesRegex(ValueError, 'persist'):
            self.save()
        self.device.run.assert_not_called()

    def test_wrong_device(self):
        self.product = 'other'
        with self.assertRaisesRegex(ValueError, 'unexpected device'):
            self.save()
        self.assertFalse(self.dest.exists())

    def test_stock_android(self):
        self.assertEqual(backup.inventory(self.device)['ro.product.device'], 'uke')
        with self.assertRaisesRegex(ValueError, 'ADB must already run as root'):
            backup.backup(self.device, self.dest)
        self.assertFalse(self.dest.exists())


if __name__ == '__main__':
    unittest.main()
