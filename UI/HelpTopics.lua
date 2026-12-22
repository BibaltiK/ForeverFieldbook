local _, ns = ...

local icons = ns.Constants.icons

-- Topics of the help window, in the order of its topic list. A topic with a
-- `module` takes the title and icon of that tab and is shown when the help
-- opens on it. Every text is an English locale key. A section holds
-- paragraphs (strings) and actions ({ what you do, what happens }).
ns.UI.Help.topics = {
    {
        id = "window",
        title = "Window and navigation",
        icon = icons.notes,
        sections = {
            {
                title = "Opening the Fieldbook",
                { "/ff or /fieldbook", "Opens or closes the window." },
                {
                    "Minimap button",
                    "Left-click opens or closes the window, right-click opens the settings. Drag it to move it around the minimap.",
                },
                { "Addon compartment", "Opens or closes the window from the addon menu at the minimap." },
                { "Escape", "Closes the window." },
            },
            {
                title = "The window",
                { "Drag the window", "Moves it. Its position is kept." },
                { "Drag the bottom right corner", "Changes the size of the window. The size is kept." },
                {
                    "? in the title bar",
                    "Opens or closes this help. It starts with the topic of the open tab and follows when you change tabs.",
                },
                { "Settings", "The button at the bottom right opens the options." },
                "The line below the title shows the version and whether account or character mode is active. The line at the bottom counts notes, documents, mobs, NPCs, items, recipes and completed quests.",
            },
            {
                title = "Tabs and going back",
                { "Click a tab", "Opens its section. The tabs on the left are grouped by topic." },
                {
                    "Green number beside a tab",
                    "Counts the entries that are new since you last opened that tab in this session. Hover the tab for the text.",
                },
                {
                    "Back",
                    "Returns to the tab and entry that were open before. Up to 50 steps are kept; opening the window anew starts over.",
                },
            },
        },
    },
    {
        id = "lists",
        title = "Lists, filters and grouping",
        icon = "Interface\\Icons\\INV_Misc_Note_06",
        sections = {
            {
                title = "Search box",
                {
                    "Type in the search box",
                    "Filters the list while you type. The grey hint in the box tells what it searches.",
                },
                { "X in the search box", "Clears the search." },
                { "Escape in the search box", "Clears the search and leaves the box." },
                "Prefixes such as mob: or zone: find records through their connections. They are explained under Search prefixes.",
            },
            {
                title = "Filter and sort",
                {
                    "Buttons above the list",
                    "Some tabs split their list into kinds, such as mobs, NPCs and merchants. Click one to show that kind.",
                },
                {
                    "Filter",
                    "Opens the filters and the sort order of the tab. Choices within one filter widen the list, different filters narrow it.",
                },
                { "All in a filter", "Clears the choices of that filter." },
                {
                    "Zone filter",
                    "Shows every zone until you choose zones yourself. Current zone and No zone are choices of their own. With the option Zone filters follow the current zone, it follows the zone you are in instead.",
                },
                { "Sort in the Filter menu", "Chooses the order of the list, for example A-Z, newest or most kills." },
                {
                    "Round button between the menus",
                    "Resets filters and grouping at once. The sort order stays.",
                },
                { "Reset button on a menu", "Resets only that menu." },
                "Filters, sort order and grouping are kept per account.",
            },
            {
                title = "Date filter",
                {
                    "Date in the Filter menu",
                    "Keeps records from today, yesterday, the last 7 or 30 days, or a period of your own.",
                },
                {
                    "Period...",
                    "Opens a dialog for the first and last day, written like the example in the dialog. An empty last day means today. Enter applies, Escape cancels.",
                },
                {
                    "Date of",
                    "Chooses what is compared: when an entry was added, or its last activity such as the last sighting, loot or change.",
                },
            },
            {
                title = "Groups and rows",
                { "Group by", "Splits the list into groups, for example by zone, level or type." },
                { "Click a group heading", "Folds or unfolds that group." },
                { "- / + button", "Folds or unfolds all groups of the list at once." },
                { "Click a row", "Opens its details on the right." },
                { "Right-click a row with a place", "Sets a waypoint to that place." },
                { "Hover a row", "Shows the tooltip of the item or spell, where there is one." },
                {
                    "Shift-click a row",
                    "Puts the link of its item, spell or quest into the chat, and opens the chat input if none is open. The big icon of an item or a collection entry does the same.",
                },
                "A star on an icon marks a goal. A mark on an item icon shows a quest item, an item that starts a quest or an item needed for a quest.",
            },
        },
    },
    {
        id = "prefixes",
        title = "Search prefixes",
        icon = icons.search,
        sections = {
            {
                "Every search box, including the search tab, understands prefixes that find records through their connections.",
                {
                    "item:name",
                    "Records connected to an item. In the bestiary, item:linen lists creatures that drop linen.",
                },
                {
                    "mob:name or npc:name",
                    "Records connected to a creature. In the items tab, mob:wolf lists what wolves drop or sell.",
                },
                { "zone:name", "Records from a zone, for example zone:westfall." },
                { "tag:name", "Notes with that tag, for example tag:quest." },
                { "Quotes", 'Values with spaces go in quotes, for example zone:"Elwynn Forest".' },
                "Several prefixes must all match, and the remaining text still searches names. A tab without such a connection shows nothing for that prefix.",
            },
        },
    },
    {
        id = "details",
        title = "Detail views",
        icon = "Interface\\Icons\\INV_Misc_Book_08",
        sections = {
            {
                title = "Links",
                {
                    "Click a linked entry",
                    "Opens its own record, for example the creature that drops an item. Back returns to the entry before.",
                },
                { "Click a group heading", "Folds or unfolds that group of the detail view." },
                { "Hover an item or spell", "Shows its tooltip from the game." },
                "Drop chances are coloured by how reliable they are: red below 15 drops, yellow from 15 and green from 60.",
            },
            {
                title = "Buttons at the bottom",
                {
                    "Set goal",
                    "Marks the record as a goal. A star then shows it in the lists. Click Goal set to remove the goal.",
                },
                {
                    "Show on map",
                    "Shows every recorded place of the record. The map opens at your current zone if the record has a place there, otherwise at the zone of its first place.",
                },
                {
                    "Add note",
                    "Opens a new note linked to the record; it is stored when you save it. The record lists its notes, and the note opens the record again.",
                },
                {
                    "Forget",
                    "Deletes the record. In the bestiary this happens at once; the library and encounters ask first.",
                },
            },
        },
    },
    {
        id = "map",
        title = "Places and the world map",
        icon = icons.location,
        sections = {
            {
                { "Click a place", "Opens the world map at its zone and highlights it." },
                { "Right-click a place", "Sets a waypoint to it." },
                { "Click a pin on the world map", "Sets a waypoint to it. Hover a pin for its name." },
                {
                    "TomTom",
                    "When TomTom is installed and Use the TomTom arrow is on, waypoints are set there and its arrow shows the way. Otherwise the game's own map pin is used.",
                },
                "Creatures and gathered items keep up to 30 places per zone; places close to each other are merged. A sighting uses your own position and is approximate; looting, trading and quest windows make a place precise. When a zone is full, a precise place replaces its oldest one; other zones keep their places.",
                "Pins appear only on the map of their zone, not on the continent or world map. Switch the open map to another zone to see the places there.",
                "Dungeons have no coordinates, and the map cannot be opened during combat.",
                "Notes with a place appear as pins when Show notes on the world map is on. The size of the pins is set in the options.",
            },
        },
    },
    {
        id = "abilities",
        title = "Abilities window",
        icon = "Interface\\Icons\\INV_Misc_Eye_01",
        sections = {
            {
                "A small window shows the recorded abilities of the mob you target: its spells and their effects, and how often it was seen casting.",
                {
                    "Drag the window",
                    "Moves it unless it is locked. The lock in its bottom right corner fixes its place or frees it again.",
                },
                {
                    "/ff target",
                    "Keeps the window open without a target, also after a reload, until you right-click it or type /ff target again. It starts open this way.",
                },
                {
                    "Show abilities of the target",
                    "This option turns the window on or off. Show target window does the same as /ff target.",
                },
                "The client hides creature casts and auras during combat. Spells that dealt damage or healed come from the client's damage meter, which has to be on.",
            },
        },
    },
    {
        id = "errands",
        title = "Errands",
        icon = "Interface\\Icons\\INV_Misc_Bag_10",
        sections = {
            {
                title = "Adding errands",
                "Errands are a shopping list per character: items you want to craft, buy, gather or loot, with the amount you want.",
                {
                    "Bag button in the items and recipes tabs",
                    "Adds the item, or the result of a learned recipe, with the amount you enter. A recipe you have not learned yet is added to be learned.",
                },
                { "To the errands in the professions tab", "Adds the items of the crafts you planned." },
                {
                    "Bag button in the quests tab",
                    "Adds what the quest needs. Its errands are grouped below the quest and leave the list when you turn it in or abandon it.",
                },
                {
                    "Add errands of accepted quests",
                    "With this option, on by default, accepting a quest adds what it needs by itself.",
                },
            },
            {
                title = "The errands window",
                { "/ff errands", "Opens or closes the window. Show errands in the options does the same." },
                "Every errand is a tree: the amount in your bags and bank against the amount wanted, the crafts left, the reagents you craft yourself, and for the rest the cheapest merchant, a gathering place or the creature with the best drop chance and how many others drop it. Each item takes one line. Instead of its icon it shows a mark of how it is obtained (hammer, coin, pick, skull, book, question mark) or a tick once it is done; its tooltip tells the source in words. Quests and groups head their errands in gold with a bar of how many are done. Stock counts once for all errands; the top line adds up the merchant prices.",
                {
                    "Click the plus or minus of an item",
                    "Folds what is below it in or out. The two small buttons at the right end of the top line fold all.",
                },
                { "Ctrl-click an item", "Opens it in the Fieldbook." },
                { "Click another entry", "Opens it, such as a quest or a recipe to learn." },
                { "Click a section header", "Folds Quests, Own errands or Hidden." },
                "A folded quest or group tells how many errands it keeps below. A filter that brings errands to show below it unfolds it.",
                { "Big button in the title", "Minimizes the window to its title, like the quest tracker." },
                {
                    "Tracked errands",
                    "While errands are tracked, a small tracker shows only them instead of the window. Its plus shows the whole list, whose big button goes back to the tracker.",
                },
                {
                    "Gear in the title",
                    "Filters by done and hidden errands, quests and groups, and how an errand is obtained. Hidden errands it shows gather grey in the section Hidden at the end. The top line counts what the filter hides.",
                },
                {
                    "Drag the window or its lower right corner",
                    "Moves or resizes it unless it is locked. Its look is set on the options page Windows.",
                },
            },
            {
                title = "Right-click menu",
                {
                    "Track or Untrack",
                    "Tracks an errand, or every errand of a quest or a group, like the quest tracker.",
                },
                {
                    "Hide or Show",
                    "Takes an errand, a quest or a group out of the window, or brings it back.",
                },
                "With the option Show hidden errands where they can be obtained, a hidden errand comes back among the shown ones while you are in a zone where a recorded merchant, gathering place or creature has something it still needs. It is marked Obtainable here.",
                "A done errand shows with the done ones even when it is hidden. It has a tick, and its amount such as 1/1 is green, also on grey rows. Red marks only an item never seen or without a known source.",
                {
                    "Move to group",
                    "Puts an errand of no quest into a group of your own, or into a new group you name.",
                },
                {
                    "Rename or dissolve",
                    "Changes the name of your group or dissolves it; its errands stay on the list.",
                },
                {
                    "Remove",
                    "Removes the errand, quest or group after asking. The option Ask before removing an errand turns the question off.",
                },
                "Only quests for which you craft something or learn a recipe show, with everything they need, as the objective tracker shows the others; the option Show quests without crafting shows all. By default only quests tracked in the quest log show; the options page Errands turns that off, fits the window to its content, and hides it in combat or lets clicks through it, both on by default.",
            },
        },
    },
    {
        id = "commands",
        title = "Commands",
        icon = "Interface\\Icons\\Trade_Engineering",
        sections = {
            {
                { "/ff", "Opens or closes the window. /fieldbook works the same." },
                {
                    "/ff and a tab",
                    "Opens that tab: dashboard, search, goals, notes, collection, bestiary, books, lore, items, quests, recipes, crafting, fishing, resources, encounters, instances or chronicle.",
                },
                {
                    "/ff note and a text",
                    "Saves a note with that text at your position. Without a text a new note opens.",
                },
                { "/ff target", "Keeps the abilities window open, or closes it again." },
                { "/ff errands", "Opens or closes the errands window." },
                { "/ff pause", "Pauses or resumes all recording." },
                { "/ff settings", "Opens the options." },
                { "/ff debug and /ff timing", "Switches for developers." },
            },
        },
    },
    {
        id = "settings",
        title = "Settings and data",
        icon = "Interface\\Icons\\INV_Misc_Gear_01",
        sections = {
            {
                title = "Options",
                {
                    "Settings",
                    "Opens the options of the Fieldbook in the game settings. Hover an option for its explanation.",
                },
                {
                    "Character mode",
                    "Shows only what this character recorded. Account data keeps being recorded, so switching back shows everything again.",
                },
                { "Pause recording", "Stops all recording until you turn it on again. Nothing is deleted." },
                {
                    "Choose what is recorded",
                    "Turns single categories such as bestiary, items or library on or off.",
                },
                {
                    "Font sizes",
                    "Makes the texts of tabs, overview, lists, detail views, books and notes larger or smaller.",
                },
                {
                    "Windows",
                    "Background opacity and border of the errands and abilities windows, for each window on its own.",
                },
                {
                    "Errands",
                    "Adds the errands of accepted quests by itself, shows only quests tracked in the quest log or also quests without crafting, fits the height of the errands window to its content, and hides it in combat or lets clicks through it.",
                },
                { "Language", "Client language, English or German. The change needs a reload of the interface." },
            },
            {
                title = "Data",
                "The data page has its own choice of account or character data. It does not change what the Fieldbook shows.",
                { "Export", "Shows a data set as text. Ctrl+C copies it. Export all takes every set." },
                {
                    "Import...",
                    "Paste an export with Ctrl+V and check it. Merge adds new entries; Replace overwrites the chosen sets after asking.",
                },
                {
                    "Delete older...",
                    "Removes entries whose last activity lies more days back than you enter. The number of entries is shown first.",
                },
                { "Reset", "Clears a data set after asking. Reset all data clears all of them." },
            },
        },
    },
    {
        module = "dashboard",
        sections = {
            {
                "The overview sums up your records and what is around you.",
                { "Click a tile", "Opens its tab. If something was added today, the newest entries come first." },
                { "Hover a tile", "Counts what was added today; the goals tile lists your open goals." },
                {
                    "Place menu beside Here in",
                    "Shows the records of another place: quests, creatures, resources, fishing places and merchants. The first choice returns to where you are.",
                },
                { "Click an entry under Here in", "Opens its record." },
                { "Click an entry under Recently recorded", "Opens that entry." },
            },
        },
    },
    {
        module = "search",
        sections = {
            {
                "Searches all tabs at once and groups the results by tab. Each tab shows its first hits.",
                {
                    "Type at least two characters",
                    "Starts the search. Prefixes such as mob: or zone: also work on their own.",
                },
                { "Click a result", "Opens it in its own tab. Back returns to the search." },
                { "Click a group heading", "Folds or unfolds the results of that tab." },
            },
        },
    },
    {
        module = "goals",
        sections = {
            {
                "Goals are set with Set goal in the detail view of a creature, item, recipe, quest, fishing place or resource place.",
                { "Click a goal", "Opens its record." },
                { "Remove reached goals", "Clears every goal that is reached." },
                "Items are reached once they are in your bags or bank. Creatures are reached after a kill once no goal item they drop is missing. Recipes are reached when learned, quests when completed. Fishing and resource places stay as bookmarks.",
                "Open goals come first, and reaching a goal is announced in the chat.",
            },
        },
    },
    {
        module = "notes",
        sections = {
            {
                title = "List",
                { "New note", "Opens an empty note. It is stored when you save it." },
                { "Filter", "Filters notes by tag and date." },
                { "Group by", "Groups notes by their first tag or by the zone of their place." },
            },
            {
                title = "Editor",
                {
                    "Title, tags and text",
                    "Changes are kept only when you save them. Separate several tags with commas.",
                },
                {
                    "Save note in",
                    "Chooses account mode (all characters) or character mode (this character only) for the note. Saving moves the note there, and the view switches to that mode.",
                },
                {
                    "Shift-click an item, quest or spell",
                    "Adds its link to the text while the text has the focus. Linked entries are listed under Mentioned and open their records.",
                },
                { "Set place", "Stores your current position with the note." },
                { "Click the place", "Shows it on the world map. Right-click sets a waypoint." },
                { "Remove", "Removes the place from the note." },
                { "Click the linked record", "Opens the record the note was written for." },
                { "Unlink", "Removes the link to that record." },
                {
                    "Save",
                    "Saves the note. Leaving a note with unsaved changes asks whether to save, discard or cancel them.",
                },
                { "Delete", "Deletes the note after asking." },
                { "/ff note and a text", "Writes a note at your position without opening the window." },
            },
        },
    },
    {
        module = "collection",
        sections = {
            {
                "Mounts and pets are read from the game's journals, so whether you own them is always current.",
                { "Buttons above the list", "Switch between all entries, mounts, pets and tracked items." },
                { "Filter", "Shows collected or missing entries." },
                {
                    "Item ID or link",
                    "Enter an item ID or item link and press Enter or Track item to track an item or toy.",
                },
                { "Untrack", "In the detail view, stops tracking an item." },
                "Tracked items belong to the data mode that is active when you add them.",
            },
        },
    },
    {
        module = "bestiary",
        sections = {
            {
                title = "List",
                {
                    "Mobs, NPCs and Merchants",
                    "Switch between attackable creatures, friendly creatures and merchants.",
                },
                {
                    "Filter",
                    "Status (killed, not killed, with loot, with money), type, rarity, service of an NPC, zone and date.",
                },
                {
                    "Sort",
                    "A-Z, newest, last seen, average money or total value per kill, most kills, highest or lowest level.",
                },
                { "Group by", "Zone, level, type or rarity." },
            },
            {
                title = "Detail view",
                "Shows level, type, kills, money, loot with drop chances, the stock of a merchant, services, abilities, quests, places and a 3D model.",
                { "Click loot, stock or a quest", "Opens that record." },
                { "Hover an ability", "Shows the spell tooltip. Abilities list their effects and how they were seen." },
                {
                    "Named in",
                    "When quest texts or writings name the creature: its register entry in the lore tab and the stories that name it.",
                },
                { "Forget", "Deletes the creature at once, without asking." },
                "Rare creatures show when they were last seen and about how often they appear. When you see one, it is reported in the chat with a sound.",
            },
        },
    },
    {
        module = "compendium",
        sections = {
            {
                "Every item that dropped, was a quest reward, was sold by a merchant or arrived by mail, and what you wear or keep in your bags, bank or an opened guild bank tab.",
                { "Filter", "Quality, origin, zone and date." },
                { "Sort", "A-Z, Z-A, newest, most finds or quality." },
                { "Group by", "Quality or origin." },
                {
                    "Detail view",
                    "Lists merchants with prices, mobs with drop chances, fishing and gathering places, and the quests and recipes that need or reward the item.",
                },
                {
                    "Auction price",
                    "Shown when Auctionator, TradeSkillMaster, AuctionMaster, Auction House DataBase or Auctioneer knows the item, with the addon and the age of its price. Show auction prices in the options turns it off.",
                },
                { "Click an entry in the detail view", "Opens that merchant, mob, place, quest or recipe." },
                {
                    "Errands button",
                    "Adds the item to your errands with the amount you enter, if you can craft, buy, gather or loot it.",
                },
            },
        },
    },
    {
        module = "books",
        sections = {
            {
                "Every book and writing you opened, with all its pages on one sheet.",
                { "Show in the Filter menu", "All, books, documents, or writings that are only partially recorded." },
                {
                    "Sort and Group by",
                    "A-Z or recently read; grouped by continent and zone or by zone. A search opens every group.",
                },
                { "Search box", "Also searches the text of the pages." },
                { "Scroll the pages", "Reads the writing. Each page shows its number." },
                {
                    "Origin above the pages",
                    "The item the writing was read from, or where and in which dungeon it was found; who handed out, sold or dropped the item; its quests and to whom it goes back. A click opens the entry or shows the place on the map; Show on map shows the places of finding and handing in together.",
                },
                {
                    "Stories in the origin list",
                    "The stories of the lore tab that show the writing as their background.",
                },
                {
                    "Read aloud",
                    "With the Spoken Readables addon, reads from the page you scrolled to. Stop ends it.",
                },
                {
                    "Copy and mark",
                    "Shows the whole text, selected for Ctrl+C; select a passage with the mouse to copy only that. The highlighter colors the selection in one of four inks, Remove marking takes it off, Marked passages lists all marks to copy.",
                },
                { "Forget", "Deletes the writing after asking." },
                "Pages are captured when you open a book, unless that is turned off in the options.",
            },
        },
    },
    {
        module = "lore",
        sections = {
            {
                "The stories of your quests. Quests of one storyline of the Warcraft Wiki (shipped with the addon), one quest line or one chain belong together; other quests join a story when their texts name the same rare persons, places, groups or items, or when they share a quest giver or an objective. Only quests you recorded appear.",
                {
                    "Stories and Register",
                    "Stories lists the bundled quests; Register lists every person, place, group and item the quest texts and writings name.",
                },
                {
                    "Filter, Sort and Group by",
                    "Register shows a kind of term; A-Z, size or recently met; date; stories grouped by continent or zone.",
                },
                {
                    "Chapters on the parchment",
                    "Each quest of the story with its description and completion, or its objective when both are missing: storylines in their order with side quests last, then quest lines in their order, then the other quests in the order you met them. A chapter whose quest window you have not opened yet reads the stored text of the Fieldbook and says so; the game's text replaces it when you meet the quest.",
                },
                {
                    "Participants and Background",
                    "The rare terms the story names, and the writings of your library that name them too.",
                },
                {
                    "Right-click a chapter",
                    "Moves the quest into another or a new story, takes it out, gives it back to the bundling, or reads it aloud.",
                },
                {
                    "Right-click a quest in the Quests tab",
                    "Opens the same menu for any quest, also one that is in no story yet. Its detail view shows In no story with the same right-click.",
                },
                {
                    "Correct...",
                    "Renames the story, merges it into another, or undoes every correction. Right-click a participant to stop bundling by it.",
                },
                {
                    "Read aloud",
                    "With the Spoken addon and its quest voices, plays every chapter in order. Stop ends it.",
                },
                "Bestiary, library and quest details link back to the stories and the register.",
            },
        },
    },
    {
        module = "quests",
        sections = {
            {
                { "Filter", "Status (active, completed, not accepted), zone and date." },
                { "Sort and Group by", "A-Z, newest or level; grouped by zone or status." },
                {
                    "Detail view",
                    "Shows status, level, quest line, the quest text, its story, who starts and ends the quest, objectives, items handed over on accepting, needed items, rewards and places.",
                },
                { "Click an item or creature", "Opens its record." },
                {
                    "Click a part of the quest text",
                    "Opens the description, objective, progress or completion text to read and copy. The quest windows give these texts; they are kept after the quest left the log. A part the quest window has not given yet shows the stored text of the Fieldbook, marked (stored), until the game gives its own. With the QuestieDB addon, a quest without either objective shows the one QuestieDB has.",
                },
                {
                    "Before and After",
                    "The recorded quests before and after this one in its quest line, or in the chain of quests you accepted one after another.",
                },
                {
                    "Story",
                    "Opens the story of the lore tab the quest belongs to. Right-click it, In no story, or the quest in the list to move the quest into a story.",
                },
                {
                    "Read aloud",
                    "With the Spoken addon and its quest voices, plays the quest. Stop ends it.",
                },
                {
                    "Click an objective",
                    "Opens the recipe when the objective names a recorded recipe or the item it makes.",
                },
                {
                    "Errands button",
                    "Adds the items the quest needs. An objective that names a recipe is crafted, or its recipe learned first.",
                },
            },
        },
    },
    {
        module = "recipes",
        sections = {
            {
                "Recipes are recorded when you learn one or open a profession window.",
                { "Filter", "Learned or not learned, profession and date." },
                { "Sort and Group by", "A-Z or newest; grouped by profession." },
                { "Detail view", "Shows the result and the reagents with their amounts." },
                { "Click the result or a reagent", "Opens that item." },
                {
                    "Errands button",
                    "Adds the result of a learned recipe to your errands, or the recipe itself while you have not learned it, with the amount you enter.",
                },
            },
        },
    },
    {
        module = "crafting",
        sections = {
            {
                "Counts what you craft: how often and how many items it made, from now on.",
                {
                    "Your professions",
                    "The bar above the list shows your skill per profession; its tooltip the known recipes and crafts. Click one to list only its recipes.",
                },
                { "Filter", "Crafted, never crafted or all known recipes, profession and date." },
                { "Sort and Group by", "A-Z, most crafted or newest; grouped by profession." },
                {
                    "Detail view",
                    "Shows the result, your skill-ups and, in account mode, the crafts per character.",
                },
                {
                    "Crafts to plan",
                    "Lists the reagents for that many crafts with the amount in your bags, where to get them and the profit at merchants or at the auction house, whichever is better.",
                },
                {
                    "To the errands",
                    "Adds the planned items to your errands. The help topic Errands explains their window.",
                },
            },
        },
    },
    {
        module = "fishing",
        sections = {
            {
                "Every place where you caught something, by zone and subzone.",
                { "Search box", "Finds a place by its name or by its catch." },
                { "Sort and Group by", "A-Z, newest or most catches; grouped by zone." },
                {
                    "Detail view",
                    "Shows the catches with their chance, your fishing skill and the places on the map.",
                },
                { "Click a catch", "Opens that item." },
            },
        },
    },
    {
        module = "gathering",
        sections = {
            {
                "Every place where you gathered herbs, mined or skinned, by zone and subzone.",
                { "Filter", "Profession, zone and date." },
                { "Sort and Group by", "A-Z, newest or most gathered; grouped by zone or profession." },
                {
                    "Detail view",
                    "Shows each source with its gathers, the chance of its items, your skill and the positions of the finds.",
                },
                { "Click an item", "Opens that item." },
            },
        },
    },
    {
        module = "encounters",
        sections = {
            {
                "Players you grouped, traded, whispered, duelled, emoted or exchanged buffs with. Only names are stored, never texts.",
                { "Search box", "Finds a player or guild." },
                { "Filter", "Class, interaction and date." },
                { "Sort and Group by", "Recent, A-Z or most encounters; grouped by class or guild." },
                { "Forget", "Deletes all encounters with that player after asking." },
                { "Right-click a player", "Opens the game's player menu to whisper, invite or befriend them." },
                "Hovering a known player in the game shows your encounters in the tooltip.",
            },
        },
    },
    {
        module = "instances",
        sections = {
            {
                "Dungeons, raids and scenarios you visited. Every visit is a run; going back in within 15 minutes, such as after a wipe, continues it unless the instance was reset.",
                { "Filter", "Kind, zone of the entrance and date." },
                { "Sort and Group by", "Last visit, A-Z or most visits; grouped by kind or continent." },
                {
                    "Detail view",
                    "Shows visits, time inside, your level, deaths, looted money and the current instance lock, then the boss fights with kills, wipes and the fastest kill, the loot of each boss and the other loot, the runs and the creatures, quests and documents found there.",
                },
                {
                    "Click a boss",
                    "Opens it in the bestiary: the creature the end of the fight named, else the first creature that died right after it, else the creature of the bestiary with the boss's name.",
                },
                {
                    "Read aloud, right-click a boss",
                    "With the Spoken addon and its voices for places and bosses, plays the story of the instance or of the boss.",
                },
                "Loot is what reaches your bags inside, also items won by a roll. Items still rolled for or left in the corpse only count as seen; purchases, trades and quest rewards are no loot.",
            },
        },
    },
    {
        module = "chronicle",
        sections = {
            {
                "A diary of what happened, day by day and grouped by month.",
                {
                    "Kind in the Filter menu",
                    "Chooses the kinds of events, such as level ups, deaths or new creatures.",
                },
                { "Click a day", "Shows its events on the right." },
                { "Click an event", "Opens its record or shows its place on the map." },
            },
        },
    },
}
