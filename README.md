# Phosphorus plugin

This plugin contains the Claude skill for a Phosphorus mesh. Each release of Phosphorus publishes this plugin from `plugin/` in the phosphorus repository. The next release replaces all changes that you make to the files in this location.

The marketplace also contains `bismuth`, the skill for the Bismuth language. Each bic release from ryan/bismuth publishes this skill (`tools/claude-skill/bismuth`) to `plugins/bismuth`. To install this skill in Claude Code, use `/plugin install bismuth@phosphorus`. To install this skill in claude.ai, install Bismuth from the same marketplace.

1. Add the marketplace and install the plugin:
   - Claude Code: Use `/plugin marketplace add https://github.com/pmghartman/phosphorus-marketplace`. Then use `/plugin install phosphorus@phosphorus`. To turn on auto-update for the marketplace, use `/plugin` and go to Marketplaces.
   - claude.ai, Claude Desktop or Cowork: Select Customize, Plugins, Add marketplace. Type `https://github.com/pmghartman/phosphorus-marketplace`. Then install Phosphorus.
2. Add the connector of your mesh, `https://<your mesh domain>/api/mcp`. The page Settings › agents of your mesh (`https://<your mesh domain>/settings/agents`) shows this address.
   - Claude Code: `claude mcp add --transport http --scope user phosphorus https://<your mesh domain>/api/mcp`
   - claude.ai, Claude Desktop or Cowork: Select Customize, Connectors, Add custom connector.

The connector signs in with your mesh user name and password. The permissions of the connector are the permissions of your role.

In Claude Code, the plugin also has two hooks. They run in a checkout whose `origin` is on the domain of your mesh or on `git.<domain>`.

- The first hook runs before each edit, and before each shell command that contains `git commit` or `git push`. It fetches origin at most every 10 minutes for each session and checkout. After a fetch, if the checkout is behind `origin/<default>` or behind its upstream, the hook stops the call and shows how to update the checkout. It then does not stop another call in that checkout for 10 minutes.
- The second hook runs when Claude stops. If the branch is pushed and has commits that are not in the default branch, the hook tells Claude to open the ticket and to ask you about the merge. It does this one time for each pushed commit at the tip of the branch. It does nothing if Claude already asked in that turn.
