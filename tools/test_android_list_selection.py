import unittest
from unittest.mock import patch

import check_android_list_selection as selection


class AndroidListSelectionTest(unittest.TestCase):
    def test_reads_only_the_app_task_from_recent_task_headers(self):
        dump = """  * Recent #0: Task{33258da #8 type=home I=com.android.launcher3/.Launcher}
  * Recent #1: Task{f62e70b #13 type=standard I=com.github.dickhorner.keks/.MainActivity}
  * Recent #2: Task{ab123cd #15 type=standard I=com.github.dickhorner.keks.other/.MainActivity}
    baseActivity={com.github.dickhorner.keks/com.github.dickhorner.keks.MainActivity}
"""
        with patch.object(selection, "adb", return_value=dump):
            self.assertEqual(selection.app_task_ids(), ["13"])

    def test_removes_the_exact_task_and_waits_for_disappearance(self):
        with patch.object(selection, "app_task_ids", side_effect=[["13"], ["13"], []]), \
                patch.object(selection, "adb") as adb, \
                patch.object(selection.time, "sleep"):
            selection.remove_from_recents()
        adb.assert_called_once_with("shell", "am", "stack", "remove", "13")

    def test_rejects_missing_or_ambiguous_tasks_without_removing_anything(self):
        for tasks in ([], ["13", "15"]):
            with self.subTest(tasks=tasks), \
                    patch.object(selection, "app_task_ids", return_value=tasks), \
                    patch.object(selection, "adb") as adb:
                with self.assertRaises(AssertionError):
                    selection.remove_from_recents()
                adb.assert_not_called()


if __name__ == "__main__":
    unittest.main()
