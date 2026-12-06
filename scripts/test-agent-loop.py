import importlib.util
from pathlib import Path
import unittest
from unittest.mock import Mock, patch

spec = importlib.util.spec_from_file_location("agent_loop", Path(__file__).with_name("agent-loop.py"))
loop = importlib.util.module_from_spec(spec)
spec.loader.exec_module(loop)

class AgentLoopTests(unittest.TestCase):
    def test_first_pass(self):
        agent, verify, scope = Mock(return_value=0), Mock(return_value=(0, "")), Mock(return_value=["a.swift"])
        ok, _ = loop.run_loop("task", "rules", agent, verify, scope)
        self.assertTrue(ok)
        self.assertEqual(agent.call_count, 1)
        self.assertEqual(verify.call_count, 1)

    def test_repair_receives_failure_log(self):
        agent, scope = Mock(return_value=0), Mock(return_value=["a.swift"])
        verify = Mock(side_effect=[(1, "specific failure"), (0, "")])
        ok, _ = loop.run_loop("task", "rules", agent, verify, scope)
        self.assertTrue(ok)
        self.assertIn("specific failure", agent.call_args.args[0])

    def test_stops_after_three_repairs(self):
        agent, verify, scope = Mock(return_value=0), Mock(return_value=(1, "failure")), Mock(return_value=["a.swift"])
        ok, _ = loop.run_loop("task", "rules", agent, verify, scope)
        self.assertFalse(ok)
        self.assertEqual(agent.call_count, 4)
        self.assertEqual(verify.call_count, 4)

    def test_agent_error_stops(self):
        agent, verify = Mock(return_value=1), Mock()
        ok, _ = loop.run_loop("task", "rules", agent, verify, Mock())
        self.assertFalse(ok)
        verify.assert_not_called()

    def test_no_change_stops(self):
        verify = Mock()
        ok, _ = loop.run_loop("task", "rules", Mock(return_value=0), verify, Mock(return_value=[]))
        self.assertFalse(ok)
        verify.assert_not_called()

    def test_scope_rejects_policy_change(self):
        with patch.object(loop, "git", side_effect=["feature/test\n", "head\n", "AGENTS.md\0", ""]):
            with self.assertRaisesRegex(RuntimeError, "Out-of-scope"):
                loop.check_scope("feature/test", "head")

    def test_scope_rejects_branch_change(self):
        with patch.object(loop, "git", return_value="main\n"):
            with self.assertRaisesRegex(RuntimeError, "branch or HEAD"):
                loop.check_scope("feature/test", "head")

    def test_scope_allows_swift(self):
        name = "Sources/FindMeCore/Room.swift"
        with patch.object(loop, "git", side_effect=["feature/test\n", "head\n", name + "\0", ""]):
            self.assertEqual(loop.check_scope("feature/test", "head"), [name])

if __name__ == "__main__":
    unittest.main()
