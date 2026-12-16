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

In Claude Code, the plugin also has a hook. The hook runs before the first edit of each session, in a checkout whose `origin` is on the domain of your mesh or on `git.<domain>`. The hook fetches origin. If the checkout is behind `origin/<default>` or behind its upstream, the hook stops the edit and shows how to update the checkout. The hook does not stop a later edit in the same session.
