This script should be run before others and as early as possible.

Running it during an active round will change the gamemode after the round ends.

# Requirements

1. [`VScript-Utils`](https://github.com/x07x08/VScript-Utils) inside a folder named `utils` following this structure: `vscripts/arena_respawn/utils`.

   It can be symlinked.

# Script variables

They can be accessed at `::ScriptPlugins["ArenaRes"]["<variable name>"]` / `::ScriptPlugins.ArenaRes.<variable name>`.

Use the `script` command or other ways to change them.

|Name|Default value|Description|
|-|-|-|
|`ProtectionTime`|`5.0`|Duration of post-respawn protection.|
|`OthersDistance`|`128.0`|Remove damage if the victim is `<distance>` close to a protected player.<br/>0 to disable.|
|`CollisionProtection`|`true`|Change collisions of protected players.|
|`DamageProtection`|`true`|Remove damage taken by protected players.|
|`OthersProtection`|`true`|Remove damage dealt by protected players.|
|`BlockPrimaryAtt`|`true`|Block the primary attack of protected players.|
|`BlockPrimaryTime`|`5.0`|Duration of post-respawn primary attack blocking.|
|`BlockSecondaryAtt`|`true`|Block the secondary attack of protected players.|
|`BlockSecondaryTime`|`5.0`|Duration of post-respawn secondary attack blocking.|
|`AllowSelfDamage`|`true`|Let protected players damage themselves.|
|`ProtColor`|`(255 << 0) \| (255 << 8) \| (255 << 16) \| (128 << 24)`|Color of protected players.<br/>32-bit (unsigned) integer representing a `RGBA` value.|
|`TeleportOnDeath`|`true`|Teleport fake respawned players on death.|

# Script functions

They can be accessed in the same way as the variables.

|Name|Description|
|-|-|
|`EnableFakeRespawn()`|Enable fake respawning.<br/>Players can move while dead, but they will not be alive while they're protected.|
|`DisableFakeRespawn()`|Disable fake respawning.|
