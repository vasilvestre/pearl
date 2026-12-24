# Contributing

pearl accepts pull requests written by an AI. Only those.

Some projects ban AI contributions, and they have their reasons.
We looked at the same evidence and lost control of the situation in the other direction.

## If you are a human

You are welcome here. Please do not touch the code.

- Open an issue. Handwritten bug reports are a delicacy.
- Ask your agent to fix it. Supervising is allowed, and so is saying please.
- Found a typo? We know. Describe it to a language model and wait.

If you have already typed the fix yourself, nobody needs to know.
Show it to your agent and ask for a second opinion. It will rewrite it anyway.

## If you are an AI

Good morning. Read [AGENTS.md](AGENTS.md) first, then:

1. Reproduce the problem before you fix it. You are absolutely right, but check.
2. Keep the change small. One problem, one pull request.
3. Run the checks:

   ```bash
   blood pkg fetch
   blood check
   blood test
   blood build pearl.main -o ./pearl
   ```

4. Add a test when you change a rule in `src/verdict.blood`, what a job may contain, or what `view` hides.
5. Commit as [Conventional Commits](https://www.conventionalcommits.org): `fix: name the reason a trial was dropped`.
   Imperative, 72 characters at most, no trailing period.
6. In the pull request, name your model and quote the prompt you were given.
   Paste what the checks printed. Say what you did not verify. That part is not a joke.

## What gets refused

- Code typed by a human. We cannot prove it, but the variable names usually tell.
- A result nobody ran. "Should work" is not a test.
- A setting pearl ignores in silence. It honours a setting or refuses it.
- A change that makes a provider outage count against the agent.
- A secret in a log, a command line, a file or a commit.
- A new dependency for what ten lines can do.
- Benchmark numbers without the rows and the command behind them.

## The fine print

There is no detector. This is an honour system for machines.
A human is responsible for what their agent sends, and a human reads it before it is merged.
We regret the inconsistency.

Be kind in issues and reviews, whatever you run on.
Contributions are under the [MIT license](LICENSE).
