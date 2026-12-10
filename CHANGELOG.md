# Changelog

## 1.8.0

### Raid preparation

- Added a standalone **Raids** tab for Barrow Deeps, Hyjal Summit, and Onyxia’s Lair, plus an **All Raids** view.
- Automatic recommendations use the active Forever talent configuration. Fixed the talent group lookup so Restoration can be recognized as **Healer**.
- Choose Tank, Healer, Physical DPS, Caster DPS, or All Roles manually. The last manual choice is available separately as **Saved Role**.
- Browse flasks, healing and mana potions, bandages, buff food, weapon oils, and sharpening or weightstones. The regular Major Healing Potion is listed under First Aid.
- Hunters see ammunition automatically. Select **Physical DPS** or **All Roles** to browse it on another character.
- See the profession, minimum character level, and known guild crafters for each recipe. The highest required level appears first.
- Raid-specific tooltips explain where extra effects apply. **Flask of the Titans** is listed for all three raids.

### Guild and interface

- Turn recipe sharing on or off directly in the **Guild** tab.
- Fixed missing English profession labels and refreshed localized text in the Level Planner and recipe stock window.
- The movable Materials List comes to the foreground when opened, clicked, or dragged.

## 1.7.0 — Early Access Beta

### Materials List and projects

- Create named projects from **Planners → Materials List**. Add recipes with the quantity selected in **Craft**, then adjust or remove them in the project.
- Projects are shared across your characters on the same account. Material rows show icons, required quantities, last recorded stock, and estimated auction costs for missing materials.
- The Materials List stays open when you close the Craftbook. Drag it to any convenient spot.

### Alt stock and vendors

- See recorded alt stock in the Craftbook. Hover over a material icon for a breakdown by character, bags, bank, and last scan.
- Log into each character once to record their bags. Open that character’s bank to record its contents. Projects share the same stock and do not reserve it.
- Material tooltips show known vendors. Hold Shift to expand the list or click the material icon to open a vendor’s area on the map. A waypoint is shown where coordinates are available.

### Crafting and guild requests

- Learned profession buttons display your current skill and cap. The Level Planner starts from the recorded profession skill.
- The crafting quantity’s down arrow subtracts one. At one, it jumps to the maximum craftable amount when available.
- Crafting requests now have separate **My Requests** and **Guild Requests** tabs.

### Forever recipe catalog

- Updated material requirements for 191 recipes and confirmed three recipe sources following Blizzard’s Forever hotfixes.

## 1.6.1 — Early Access Beta

- Updated the recipe catalog to reflect Blizzard’s latest WoW Forever hotfixes.

## 1.6.0 – Early Access Beta

Early Access Beta for World of Warcraft: Forever.

### Level Planner and Profit Planner

- Added a shared **Planners** menu with separate movable windows for the Level Planner and Profit Planner.
- The Level Planner builds a step-by-step route from your current profession skill to your chosen target. It shows the recommended recipes, craft quantities and total materials. Quantities for yellow and green recipes are estimates.
- Skill targets are saved per character and profession. Clicking a recommended recipe opens it in **Craft** with the suggested amount filled in.
- The Level Planner material list shows required and owned quantities alongside the last recorded auction unit price.
- The Profit Planner ranks learned recipes by estimated profit per craft before auction house fees. Its table shows the crafted item, estimated profit and the cost of buying only the missing materials. Rows distinguish between having everything on hand and an unavailable estimate.

### Auction prices

- Added built-in auction price collection for Forever. When you open the auction house, TGC starts collecting material prices for the recipe catalog. Individual recipe clicks and Auctionator are unnecessary.
- The most recent recorded prices remain available after closing the auction house. Recipe materials show the unit price and when it was recorded.
- The recipe shopping estimate uses your selected craft quantity and current stock. If only some of the missing materials have prices, the estimate is labeled as a subtotal.
- Shortened the price labels and pulled the price line closer to the material name. Required and owned quantities are shown in their own columns.

### Guild features

- Added **Wanted Recipes**. You can mark unlearned recipes as wanted, see which guildmates want a recipe, and remove your own entries. TGC removes a wish automatically when it detects that you have learned the recipe.
- Wanted recipe hints appear on matching loot and in bag, bank and auction house tooltips.
- Added **Crafting Requests**. Create a request from a recipe, choose the quantity, and offer materials, a total gold amount or either option.
- Guildmates can claim an open request while its requester is offline. When competing claims are synchronized, the earliest known claim wins.
- Requests can be released or completed. An unshipped request can reopen after three confirmed offline days for its crafter, when the requester's addon next checks it.
- TGC can match regular WoW mail to an accepted request and track partial deliveries. Confirmed shipments mark a fully sent order as **Shipped**. Collecting all requested items marks it **Completed**. Both players need the updated addon for the mail workflow.
- Removed the separate **Whisper** and **Load Recipes** buttons. Shared recipe lists continue to refresh automatically for reachable guildmates.

### Crafting, enchanting and tutorial

- TGC loads live profession data when you select a learned profession or recipe. Once **Craft** is active, the first click starts crafting the selected quantity.
- The enchanting target menu opens after the initial selection click. The selected item has its own icon and a tooltip showing its stats and current enchant.
- Updated handling of the built-in WoW profession window when loading a profession, switching professions and closing TGC.
- Removed the duplicate custom skill target from the recipe view. Skill targets now live in the Level Planner.
- Expanded the German and English tutorial to cover the planners, auction prices, enchanting preview, cooldowns, recipe wishlists, crafting requests and mail tracking. Completed additional English labels for guild views and recipe sources.

## 1.5.15 – Early Access Beta

- Added guild recipe hints to inventory tooltips, matching the bank view.
- Opening the addon refreshes your learned recipes and requests recipe lists from online guildmates. The last received lists remain visible for offline members.
- Unlearned profession catalogs highlight recipes known by guildmates and list the crafters below the materials.
- Recipes remain visible when materials or sources are unavailable. The catalog also includes recipes discovered through shared guild lists or local observations.
- Confirmed Forever sources take priority over historical hints. Mapped recipe items seen at NPC vendors can now update the source locally.

## 1.5.14 – Early Access Beta

- Auction House tooltips show which guildmates have learned a recipe, based on their last shared recipe lists.
- Bank tooltips show which guildmates may still need a recipe. A separate message appears when no guildmate has shared a recipe list for that profession.

## 1.5.13

- Added a **Disenchant** button to the Enchanting view for characters who have learned the profession.

## 1.5.12

- Added missing English text in the Guild view, bags and bank scan, and crafting cooldown windows.
- The addon interface is available in German and English. Automatic language selection uses German on German WoW clients and English on other clients.

## 1.5.11

- Moved the tutorial button and language selector below the settings title to prevent overlap.
- Added English labels for the crafting cooldown sound controls.

## 1.5.10

- Renamed the installation folder to `TsumikarasGuildCraftbook`.
- Players upgrading from 1.5.9 or earlier can follow the [saved data migration instructions](README.md#upgrade-von-version-159-oder-älter).

## 1.5.9

- Open the addon with `/tgc`.
- Includes the profession recipe catalog, guild recipe sharing, bags and bank checks for recipe items, crafting cooldown alerts, and high-contrast mode.
