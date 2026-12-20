#!/usr/bin/env bash
set -euo pipefail

# Exercise the embedded parsers against temporary files without running the
# privileged sync helper or touching the installed login theme.
python3 - "$(dirname "$0")/../src/sddm/sync.sh" <<'PY'
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest

blocks = re.findall(r"<<'PY'\n(.*?)\nPY\n", Path(sys.argv[1]).read_text(), re.S)
reader = next(block for block in blocks if 'welcomeMessageMode' in block)
writer = next(block for block in blocks if 'raw_overrides' in block)


class SettingsTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory(prefix='caelestia-sddm-settings-')
        self.addCleanup(self.directory.cleanup)
        self.config = Path(self.directory.name) / 'custom config' / 'shell.json'
        self.config.parent.mkdir()
        self.theme = Path(self.directory.name) / 'theme.conf'

    def read_settings(self, value, default='false'):
        self.config.write_text(json.dumps(value))
        return subprocess.run([sys.executable, '-c', reader, str(self.config), default],
                              capture_output=True, text=True)

    def apply(self, overrides):
        subprocess.run([sys.executable, '-c', writer, str(self.theme), overrides], check=True)
        return self.theme.read_text()

    def test_custom_config_path_and_explicit_settings(self):
        result = self.read_settings({'sddm': {'welcomeMessageMode': 1, 'backgroundVideoEnabled': False}})
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, 'enableWelcomeMessage=true\nbackgroundVideoEnabled=false\n')

    def test_reset_restores_both_theme_defaults(self):
        for default in ('true', 'false'):
            self.theme.write_text('[General]\nenableWelcomeMessage=' + ('false' if default == 'true' else 'true') + '\nbackgroundVideoEnabled=false\n')
            result = self.read_settings({}, default)
            output = self.apply(result.stdout)
            self.assertIn('enableWelcomeMessage=' + default + '\n', output)
            self.assertIn('backgroundVideoEnabled=true\n', output)

    def test_missing_config_uses_defaults(self):
        result = subprocess.run([sys.executable, '-c', reader, str(self.config), 'false'],
                                capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('enableWelcomeMessage=false\n', result.stdout)

    def test_invalid_json_fails_without_partial_overrides(self):
        self.config.write_text('{broken')
        result = subprocess.run([sys.executable, '-c', reader, str(self.config), 'false'],
                                capture_output=True, text=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stdout, '')

    def test_invalid_types_cannot_inject_theme_values(self):
        result = self.read_settings({'sddm': {'welcomeMessageMode': True, 'backgroundVideoEnabled': 'false\nInjected=true'}})
        self.assertEqual(result.stdout, 'enableWelcomeMessage=false\n')

    def test_theme_palette_other_sections_and_permissions_survive(self):
        self.theme.write_text('[General]\nprimary=#123456\nenableWelcomeMessage=false\n[Other]\nenableWelcomeMessage=original\n')
        self.theme.chmod(0o640)
        overrides = 'enableWelcomeMessage=true\nbackgroundVideoEnabled=false\nprimary=evil\n'
        output = self.apply(overrides)
        self.assertIn('primary=#123456\n', output)
        self.assertIn('[Other]\nenableWelcomeMessage=original\n', output)
        self.assertEqual(self.theme.stat().st_mode & 0o777, 0o640)
        self.assertEqual(self.apply(overrides), output)

    def test_section_without_final_newline(self):
        self.theme.write_text('[General]\nprimary=#abcdef')
        self.assertEqual(self.apply('enableWelcomeMessage=true'),
                         '[General]\nprimary=#abcdef\nenableWelcomeMessage=true\n')

    def test_missing_general_section(self):
        self.theme.write_text('[Other]\nkeep=true\n')
        self.assertEqual(self.apply('enableWelcomeMessage=false'),
                         '[General]\nenableWelcomeMessage=false\n[Other]\nkeep=true\n')


unittest.main(argv=[sys.argv[0]])
PY
