local _, ns = ...

-- Stories made of quests. Quests of one storyline of the Warcraft Wiki
-- (shipped, see StoryData), one quest line or one chain always belong
-- together. Other quests join a story when their texts name the same rare
-- persons, places, groups or items, when they share a quest giver or an
-- objective. Nothing of this is stored: the stories are worked out again from
-- the records when they are asked for after a change. Only the player's
-- corrections are kept, for the account, in ForeverFieldbookDB.lore.
--
-- Terms come from what the Fieldbook already knows: names of creatures,
-- zones, items, and parts of creature names that several creatures share,
-- such as "Defias". A term counts for a story only when it is rare: named by
-- at least two quests and by at most a tenth of them (or six).
local Lore = ns.Services.Lore
local Compat = ns.Compat
local Util = ns.Util
local StoryData = ns.Services.StoryData

-- Smallest score of two quests that puts them into one story.
local LINK_THRESHOLD = 2.5
local SAME_PARTNER_BONUS = 1.0
local SAME_OBJECTIVE_BONUS = 0.5
local MIN_DOCUMENT_COUNT = 2
local MIN_COMMON_LIMIT = 6
local COMMON_SHARE = 0.1
local MIN_TERM_LENGTH = 3
local MIN_GROUP_TOKEN_LENGTH = 4
-- Terms a story shows as its participants.
local STORY_TERMS = 12
-- Smallest sum of the weights of a story's terms a book has to name to be
-- shown as its background, and the most books a story shows.
local BOOK_THRESHOLD = 2.5
local STORY_BOOKS = 5
-- Quest ids stay below this, so two of them make one number.
local PAIR_BASE = 10000000

Lore.LINK_THRESHOLD = LINK_THRESHOLD
Lore.BOOK_THRESHOLD = BOOK_THRESHOLD

local EMPTY = {}

local dirty = true
local index
-- Mentions of each quest by questID: { stamp, terms = { termKey, ... } }.
local mentionCache = {}
-- The same for the writings of the library, by book key.
local bookCache = {}

ns.OnDataChanged(Lore, function()
    dirty = true
end)

local function corrections()
    return ns.db and ns.db.lore
end

local function quests()
    return ns.charDB and ns.charDB.quests or {}
end

-- Words of a text as the dictionary keeps them: normalized, letters and digits.
local function words(text, out)
    for word in Util.Normalize(text):gmatch("%w+") do
        out[#out + 1] = word
    end

    return out
end

-- Dictionary ----------------------------------------------------------------

local function addTerm(dictionary, name, kind, targetID)
    if type(name) ~= "string" or Compat.IsSecret(name) then
        return
    end

    local parts = words(name, {})
    if #parts == 0 then
        return
    end

    local key = table.concat(parts, " ")
    if #key < MIN_TERM_LENGTH or dictionary.terms[key] then
        return
    end

    local term = { key = key, name = name, kind = kind, target = targetID, words = parts }
    dictionary.terms[key] = term
    dictionary.count = dictionary.count + 1
    local list = dictionary.byFirst[parts[1]]
    if not list then
        list = {}
        dictionary.byFirst[parts[1]] = list
    end
    list[#list + 1] = term
end

local function byLength(left, right)
    if #left.words ~= #right.words then
        return #left.words > #right.words
    end

    return left.key < right.key
end

local function sortedIDs(store)
    local ids = {}
    for id in pairs(store or {}) do
        if type(id) == "number" then
            ids[#ids + 1] = id
        end
    end
    table.sort(ids)
    return ids
end

-- Parts of names that at least two creatures share become groups.
local function addGroups(dictionary, creatureNames)
    local seen = {}
    for _, name in ipairs(creatureNames) do
        local tokens = {}
        for token in name:gmatch("[^%s%-]+") do
            tokens[token] = true
        end
        for token in pairs(tokens) do
            seen[token] = (seen[token] or 0) + 1
        end
    end

    local groups = {}
    for token, count in pairs(seen) do
        if count >= 2 and #token >= MIN_GROUP_TOKEN_LENGTH then
            groups[#groups + 1] = token
        end
    end
    table.sort(groups)
    for _, token in ipairs(groups) do
        addTerm(dictionary, token, "group")
    end
end

local function buildDictionary()
    local dictionary = { terms = {}, byFirst = {}, count = 0 }
    local creatureNames = {}
    local Bestiary = ns.Services.Bestiary
    for _, kind in ipairs({ "npc", "mob" }) do
        local store = Bestiary.All(kind)
        for _, creatureID in ipairs(sortedIDs(store)) do
            local name = store[creatureID].name
            if type(name) == "string" and not Compat.IsSecret(name) then
                creatureNames[#creatureNames + 1] = name
                addTerm(dictionary, name, "person", creatureID)
            end
        end
    end

    local maps = {}
    for _, quest in pairs(quests()) do
        if quest.m then
            maps[quest.m] = true
        end
    end
    for _, kind in ipairs({ "npc", "mob" }) do
        for _, entry in pairs(Bestiary.All(kind)) do
            for mapID in pairs(entry.maps or {}) do
                maps[mapID] = true
            end
        end
    end
    for _, mapID in ipairs(sortedIDs(maps)) do
        addTerm(dictionary, Compat.MapName(mapID), "place", mapID)
    end
    for _, key in ipairs({ "fishing", "gathering" }) do
        for _, place in pairs(ns.charDB and ns.charDB[key] or {}) do
            if type(place.subzone) == "string" and place.subzone ~= "" then
                addTerm(dictionary, place.subzone, "place", place.mapID)
            end
        end
    end

    local items = ns.itemsDB and ns.itemsDB.items or EMPTY
    for _, itemID in ipairs(sortedIDs(items)) do
        addTerm(dictionary, items[itemID].n, "item", itemID)
    end

    addGroups(dictionary, creatureNames)
    for _, list in pairs(dictionary.byFirst) do
        table.sort(list, byLength)
    end

    return dictionary
end

-- Mentions ------------------------------------------------------------------

local function questText(questID)
    local entry = ns.Services.QuestTexts.Get(questID)
    if not entry then
        return nil
    end

    local parts = {}
    for _, part in ipairs(ns.Services.QuestTexts.PARTS) do
        if entry[part] then
            parts[#parts + 1] = entry[part]
        end
    end

    return #parts > 0 and table.concat(parts, "\n") or nil, entry
end

-- The keys of the terms `text` names, each once, longest match first.
function Lore.Mentions(dictionary, text)
    local tokens = words(text, {})
    local found = {}
    local list = {}
    local position = 1
    while position <= #tokens do
        local matched
        for _, term in ipairs(dictionary.byFirst[tokens[position]] or {}) do
            local whole = true
            for offset = 2, #term.words do
                if tokens[position + offset - 1] ~= term.words[offset] then
                    whole = false
                    break
                end
            end
            if whole then
                matched = term
                break
            end
        end

        if matched then
            if not found[matched.key] then
                found[matched.key] = true
                list[#list + 1] = matched.key
            end
            position = position + #matched.words
        else
            position = position + 1
        end
    end

    return list
end

local function mentionsOf(dictionary, questID)
    local text, entry = questText(questID)
    if not text then
        return nil
    end

    local stamp = tostring(entry.t) .. ":" .. dictionary.count
    local cached = mentionCache[questID]
    if cached and cached.stamp == stamp then
        return cached.terms
    end

    local terms = Lore.Mentions(dictionary, text)
    mentionCache[questID] = { stamp = stamp, terms = terms }
    return terms
end

local function bookText(entry)
    local Books = ns.Services.Books
    local pages = {}
    for page = 1, Books.PageCount(entry) do
        local text = Books.PageText(entry, page)
        if text and text ~= "" then
            pages[#pages + 1] = text
        end
    end

    return table.concat(pages, "\n")
end

-- The terms each writing of the library names, by book key.
local function bookMentions(dictionary)
    local result = {}
    for key, entry in pairs(ns.charDB and ns.charDB.books or EMPTY) do
        local stamp = ("%s:%d:%d"):format(
            tostring(entry.lastRead),
            ns.Services.Books.PageCount(entry),
            dictionary.count
        )
        local cached = bookCache[key]
        if not cached or cached.stamp ~= stamp then
            cached = { stamp = stamp, terms = Lore.Mentions(dictionary, bookText(entry)) }
            bookCache[key] = cached
        end
        result[key] = cached.terms
    end

    return result
end

-- Stories -------------------------------------------------------------------

local function find(parents, id)
    local root = id
    while parents[root] ~= root do
        root = parents[root]
    end
    while parents[id] ~= root do
        local nextID = parents[id]
        parents[id] = root
        id = nextID
    end
    return root
end

-- Joins the groups of two quests. `storylines` maps a group's root to the
-- shipped storyline in it; groups of two different storylines stay apart, only
-- a correction joins them.
local function union(parents, storylines, left, right)
    if not (parents[left] and parents[right]) then
        return
    end
    local leftRoot, rightRoot = find(parents, left), find(parents, right)
    if leftRoot == rightRoot then
        return
    end
    local leftStoryline, rightStoryline = storylines[leftRoot], storylines[rightRoot]
    if leftStoryline and rightStoryline and leftStoryline ~= rightStoryline then
        return
    end
    parents[leftRoot] = rightRoot
    storylines[rightRoot] = rightStoryline or leftStoryline
end

local function addPairScore(pairs_, left, right, score)
    if left == right then
        return
    end
    if left > right then
        left, right = right, left
    end
    local key = left * PAIR_BASE + right
    pairs_[key] = (pairs_[key] or 0) + score
end

-- Adds `score` to every pair of the quests of `groups` ({ key = { questIDs } }).
local function scoreGroups(pairs_, groups, score)
    for _, members in pairs(groups) do
        for first = 1, #members - 1 do
            for second = first + 1, #members do
                addPairScore(pairs_, members[first], members[second], score)
            end
        end
    end
end

local function append(groups, key, questID)
    local list = groups[key]
    if not list then
        list = {}
        groups[key] = list
    end
    list[#list + 1] = questID
end

local function resolveMerged(key)
    local merged = corrections() and corrections().merged or {}
    local seen = {}
    while merged[key] and not seen[key] do
        seen[key] = true
        key = merged[key]
    end
    return key
end

-- When the quest was met; quests added afterwards have no date.
local function metAt(quest)
    return quest.t or quest.s or quest.d or 0
end

-- Chapters come in groups: storylines first, then quest lines, each started
-- by the group met first, then the other quests in the order they were met.
-- A storyline lists its main path in story order, then its side quests; a
-- quest line keeps its order.
local function orderChapters(story, records)
    local groups = {}
    local groupOrder = {}
    local position = {}
    local loose = {}
    for _, questID in ipairs(story.quests) do
        local groupKey
        local storylineID, at = StoryData.Storyline(questID)
        if storylineID then
            groupKey = "sl:" .. storylineID
            -- Side quests (0) follow the main path.
            position[questID] = at > 0 and at or 1000 + metAt(records[questID]) / 1e10
        else
            local lineID = records[questID].ql
            local line = ns.Services.QuestLines.Get(lineID)
            if line and line.q then
                groupKey = "ql:" .. lineID
                for index, otherID in ipairs(line.q) do
                    if otherID == questID then
                        position[questID] = index
                    end
                end
                position[questID] = position[questID] or 0
            end
        end

        if groupKey then
            local list = groups[groupKey]
            if not list then
                list = {}
                groups[groupKey] = list
                groupOrder[#groupOrder + 1] = groupKey
            end
            list[#list + 1] = questID
        else
            loose[#loose + 1] = questID
        end
    end

    local function groupStart(groupKey)
        local first
        for _, questID in ipairs(groups[groupKey]) do
            local at = metAt(records[questID])
            if not first or at < first then
                first = at
            end
        end
        return first
    end
    local function groupRank(groupKey)
        return groupKey:sub(1, 3) == "sl:" and 0 or 1
    end
    table.sort(groupOrder, function(left, right)
        if groupRank(left) ~= groupRank(right) then
            return groupRank(left) < groupRank(right)
        end
        local leftAt, rightAt = groupStart(left), groupStart(right)
        if leftAt ~= rightAt then
            return leftAt < rightAt
        end
        return left < right
    end)

    local ordered = {}
    for _, groupKey in ipairs(groupOrder) do
        local list = groups[groupKey]
        table.sort(list, function(left, right)
            if position[left] ~= position[right] then
                return position[left] < position[right]
            end
            return left < right
        end)
        for _, questID in ipairs(list) do
            ordered[#ordered + 1] = questID
        end
    end

    table.sort(loose, function(left, right)
        local leftAt, rightAt = metAt(records[left]), metAt(records[right])
        if leftAt ~= rightAt then
            return leftAt < rightAt
        end
        return left < right
    end)
    for _, questID in ipairs(loose) do
        ordered[#ordered + 1] = questID
    end

    story.quests = ordered
end

-- The zone most of the story's quests were offered in.
local function mainZone(story, records)
    local counts = {}
    local best, bestCount
    for _, questID in ipairs(story.quests) do
        local mapID = records[questID].m
        if mapID then
            counts[mapID] = (counts[mapID] or 0) + 1
            if not best or counts[mapID] > bestCount or (counts[mapID] == bestCount and mapID < best) then
                best, bestCount = mapID, counts[mapID]
            end
        end
    end
    return best
end

local function storyTerms(story, mentions, weights)
    local sums = {}
    local counts = {}
    for _, questID in ipairs(story.quests) do
        for _, termKey in ipairs(mentions[questID] or {}) do
            if weights[termKey] then
                sums[termKey] = (sums[termKey] or 0) + weights[termKey]
                counts[termKey] = (counts[termKey] or 0) + 1
            end
        end
    end

    local list = {}
    for termKey, sum in pairs(sums) do
        list[#list + 1] = { key = termKey, weight = sum, count = counts[termKey] }
    end
    table.sort(list, function(left, right)
        if left.weight ~= right.weight then
            return left.weight > right.weight
        end
        return left.key < right.key
    end)
    for position = #list, STORY_TERMS + 1, -1 do
        list[position] = nil
    end

    return list
end

-- The key of a story found by the rules: its storyline, else its quest line,
-- else its strongest shared term, else its first quest.
local function autoKey(members, records, mentions, weights)
    local storylineCounts = {}
    local bestStoryline, bestStorylineCount
    for _, questID in ipairs(members) do
        local storylineID = StoryData.Storyline(questID)
        if storylineID then
            storylineCounts[storylineID] = (storylineCounts[storylineID] or 0) + 1
            local count = storylineCounts[storylineID]
            if
                not bestStoryline
                or count > bestStorylineCount
                or (count == bestStorylineCount and storylineID < bestStoryline)
            then
                bestStoryline, bestStorylineCount = storylineID, count
            end
        end
    end
    if bestStoryline then
        return "sl:" .. bestStoryline
    end

    local lineCounts = {}
    local bestLine, bestLineCount
    for _, questID in ipairs(members) do
        local lineID = records[questID].ql
        if lineID and ns.Services.QuestLines.Get(lineID) then
            lineCounts[lineID] = (lineCounts[lineID] or 0) + 1
            local count = lineCounts[lineID]
            if not bestLine or count > bestLineCount or (count == bestLineCount and lineID < bestLine) then
                bestLine, bestLineCount = lineID, count
            end
        end
    end
    if bestLine then
        return "ql:" .. bestLine
    end

    local terms = storyTerms({ quests = members }, mentions, weights)
    if terms[1] and terms[1].count >= 2 then
        return "t:" .. terms[1].key
    end

    local first = members[1]
    for _, questID in ipairs(members) do
        if questID < first then
            first = questID
        end
    end
    return "q:" .. first
end

local function defaultName(key, dictionary, records)
    local kind, rest = key:match("^(%a+):(.+)$")
    if kind == "sl" then
        return StoryData.StorylineName(tonumber(rest), records)
    elseif kind == "ql" then
        return ns.Services.QuestLines.Name(tonumber(rest))
    elseif kind == "t" then
        local term = dictionary.terms[rest]
        return term and term.name
    elseif kind == "q" then
        local questID = tonumber(rest)
        return records[questID] and ns.Services.Quests.Title(questID)
    end

    return nil
end

local function build()
    local records = quests()
    local dictionary = buildDictionary()
    local fixes = corrections() or {}
    local ignored = fixes.ignore or {}

    -- Quests that can be bundled: those with a text, a storyline, a quest line
    -- or a chain. QuestieDB names the quest before one without `pv`.
    local parents = {}
    local previousOf = {}
    local mentions = {}
    local documentCount = {}
    local textCount = 0
    for questID, quest in pairs(records) do
        local terms = mentionsOf(dictionary, questID)
        if terms then
            mentions[questID] = terms
            textCount = textCount + 1
            for _, termKey in ipairs(terms) do
                documentCount[termKey] = (documentCount[termKey] or 0) + 1
            end
        end
        local previous = quest.pv
        if not (previous and records[previous]) then
            previous = StoryData.Previous(questID, records)
        end
        previousOf[questID] = previous
        if terms or quest.ql or previous or StoryData.Storyline(questID) then
            parents[questID] = questID
        end
        -- The quest before one in a chain belongs to it, also without a text.
        if previous and records[previous] then
            parents[previous] = previous
        end
    end

    local commonLimit = math.max(MIN_COMMON_LIMIT, math.floor(COMMON_SHARE * textCount))
    local weights = {}
    for termKey, count in pairs(documentCount) do
        if count >= MIN_DOCUMENT_COUNT and count <= commonLimit and not ignored[termKey] then
            weights[termKey] = math.log(textCount / count)
        end
    end

    -- Scores of pairs of quests.
    local scores = {}
    local byTerm, byPartner, byObjective, byLine, byStoryline = {}, {}, {}, {}, {}
    for questID, terms in pairs(mentions) do
        for _, termKey in ipairs(terms) do
            if weights[termKey] then
                append(byTerm, termKey, questID)
            end
        end
    end
    for termKey, members in pairs(byTerm) do
        scoreGroups(scores, { members }, weights[termKey])
    end
    for questID in pairs(parents) do
        local quest = records[questID]
        local partners = {}
        for _, partner in ipairs({ quest.g, quest.e }) do
            if type(partner) == "number" and not partners[partner] then
                partners[partner] = true
                append(byPartner, partner, questID)
            end
        end
        for _, objective in ipairs(quest.o or {}) do
            local text = Util.Normalize(objective.text)
            if text ~= "" then
                append(byObjective, text, questID)
            end
        end
        if quest.ql then
            append(byLine, quest.ql, questID)
        end
        local storylineID = StoryData.Storyline(questID)
        if storylineID then
            append(byStoryline, storylineID, questID)
        end
    end
    scoreGroups(scores, byPartner, SAME_PARTNER_BONUS)
    scoreGroups(scores, byObjective, SAME_OBJECTIVE_BONUS)

    -- Storylines first, so a quest between two of them joins only one: then
    -- quest lines, the strongest pairs and chains, each in a fixed order.
    local storylines = {}
    for storylineID, members in pairs(byStoryline) do
        for _, questID in ipairs(members) do
            storylines[questID] = storylineID
        end
    end
    for _, groups in ipairs({ byStoryline, byLine }) do
        for _, members in pairs(groups) do
            for position = 2, #members do
                union(parents, storylines, members[1], members[position])
            end
        end
    end
    local linked = {}
    for key, score in pairs(scores) do
        if score >= LINK_THRESHOLD then
            linked[#linked + 1] = key
        end
    end
    table.sort(linked, function(left, right)
        if scores[left] ~= scores[right] then
            return scores[left] > scores[right]
        end
        return left < right
    end)
    for _, key in ipairs(linked) do
        union(parents, storylines, math.floor(key / PAIR_BASE), key % PAIR_BASE)
    end
    for _, questID in ipairs(sortedIDs(parents)) do
        local previous = previousOf[questID]
        if previous and parents[previous] then
            union(parents, storylines, questID, previous)
        end
    end

    -- Components, before the corrections.
    local components = {}
    for questID in pairs(parents) do
        append(components, find(parents, questID), questID)
    end

    local out = fixes.out or {}
    local pins = fixes.pins or {}
    local members = {}
    for _, list in pairs(components) do
        table.sort(list)
        local key = resolveMerged(autoKey(list, records, mentions, weights))
        for _, questID in ipairs(list) do
            if not out[questID] and not pins[questID] then
                append(members, key, questID)
            end
        end
    end
    for questID, key in pairs(pins) do
        if records[questID] then
            append(members, resolveMerged(key), questID)
        end
    end

    local names = fixes.names or {}
    local stories, byKey, ofQuest = {}, {}, {}
    for key, list in pairs(members) do
        local pinned = false
        for _, questID in ipairs(list) do
            if pins[questID] then
                pinned = true
            end
        end

        if #list >= 2 or pinned then
            local story = { key = key, quests = list }
            orderChapters(story, records)
            story.name = names[key]
                or defaultName(key, dictionary, records)
                or (story.quests[1] and ns.Services.Quests.Title(story.quests[1]))
                or Lore.UnnamedStory()
            story.zone = mainZone(story, records)
            story.terms = storyTerms(story, mentions, weights)
            local first, last = nil, 0
            story.maps = {}
            for _, questID in ipairs(story.quests) do
                local at = metAt(records[questID])
                last = math.max(last, at)
                if at > 0 and (not first or at < first) then
                    first = at
                end
                if records[questID].m then
                    story.maps[records[questID].m] = true
                end
                ofQuest[questID] = story
            end
            story.first = first
            story.last = last
            stories[#stories + 1] = story
            byKey[key] = story
        end
    end

    table.sort(stories, function(left, right)
        if left.name ~= right.name then
            return left.name < right.name
        end
        return left.key < right.key
    end)

    return {
        dictionary = dictionary,
        stories = stories,
        byKey = byKey,
        ofQuest = ofQuest,
        mentions = mentions,
        weights = weights,
        books = bookMentions(dictionary),
    }
end

function Lore.UnnamedStory()
    return ns.L["Untitled story"]
end

local function current()
    if dirty or not index then
        local started = debugprofilestop()
        index = build()
        dirty = false
        ns.Timing(
            ("lore: %.1f ms (%d terms, %d stories)"):format(
                debugprofilestop() - started,
                index.dictionary.count,
                #index.stories
            )
        )
    end

    return index
end

-- Every story of the active data mode, sorted by name.
function Lore.Stories()
    return current().stories
end

function Lore.Story(key)
    return key and current().byKey[key] or nil
end

function Lore.StoryOf(questID)
    return current().ofQuest[questID]
end

function Lore.Term(termKey)
    return current().dictionary.terms[termKey]
end

-- The rare terms a quest's texts name.
function Lore.QuestTerms(questID)
    local state = current()
    local list = {}
    for _, termKey in ipairs(state.mentions[questID] or {}) do
        if state.weights[termKey] then
            list[#list + 1] = termKey
        end
    end
    return list
end

-- The key a name has in the dictionary.
function Lore.KeyOf(name)
    if type(name) ~= "string" or Compat.IsSecret(name) then
        return nil
    end

    return table.concat(words(name, {}), " ")
end

-- Books -----------------------------------------------------------------------

local function byScore(left, right)
    if left.score ~= right.score then
        return left.score > right.score
    end
    return left.key < right.key
end

-- The writings of the library that name the rare terms of a story, as
-- { key = bookKey, score }, strongest first.
function Lore.StoryBooks(key)
    local state = current()
    local story = state.byKey[key]
    if not story then
        return EMPTY
    end
    if story.books then
        return story.books
    end

    local weightOf = {}
    for _, questID in ipairs(story.quests) do
        for _, termKey in ipairs(state.mentions[questID] or EMPTY) do
            weightOf[termKey] = state.weights[termKey]
        end
    end

    local list = {}
    for bookKey, terms in pairs(state.books) do
        local score = 0
        for _, termKey in ipairs(terms) do
            score = score + (weightOf[termKey] or 0)
        end
        if score >= BOOK_THRESHOLD then
            list[#list + 1] = { key = bookKey, score = score }
        end
    end
    table.sort(list, byScore)
    for position = #list, STORY_BOOKS + 1, -1 do
        list[position] = nil
    end

    story.books = list
    return list
end

-- The stories that show a writing as their background.
function Lore.BookStories(bookKey)
    local list = {}
    for _, story in ipairs(current().stories) do
        for _, book in ipairs(Lore.StoryBooks(story.key)) do
            if book.key == bookKey then
                list[#list + 1] = story
                break
            end
        end
    end

    return list
end

-- Register --------------------------------------------------------------------

local function byName(left, right)
    local leftName, rightName = Util.Normalize(left.name), Util.Normalize(right.name)
    if leftName ~= rightName then
        return leftName < rightName
    end
    return left.key < right.key
end

-- Every term a quest text or a writing names, as { key, name, kind, target,
-- quests, books, count }, sorted by name.
local function register()
    local state = current()
    if state.register then
        return state.register
    end

    local byTerm = {}
    local function add(termKey, field, value)
        local entry = byTerm[termKey]
        if not entry then
            local term = state.dictionary.terms[termKey]
            entry = { key = termKey, name = term.name, kind = term.kind, target = term.target, quests = {}, books = {} }
            byTerm[termKey] = entry
        end
        table.insert(entry[field], value)
    end
    for questID, terms in pairs(state.mentions) do
        for _, termKey in ipairs(terms) do
            add(termKey, "quests", questID)
        end
    end
    for bookKey, terms in pairs(state.books) do
        for _, termKey in ipairs(terms) do
            add(termKey, "books", bookKey)
        end
    end

    local list = {}
    for _, entry in pairs(byTerm) do
        table.sort(entry.quests)
        table.sort(entry.books)
        entry.count = #entry.quests + #entry.books
        list[#list + 1] = entry
    end
    table.sort(list, byName)

    state.register = { list = list, byTerm = byTerm }
    return state.register
end

function Lore.Terms()
    return register().list
end

-- The register entry of a term, or nil when nothing names it.
function Lore.Entry(termKey)
    return termKey and register().byTerm[termKey] or nil
end

-- The stories whose quests name a term.
function Lore.TermStories(termKey)
    local entry = Lore.Entry(termKey)
    local list = {}
    local seen = {}
    for _, questID in ipairs(entry and entry.quests or EMPTY) do
        local story = current().ofQuest[questID]
        if story and not seen[story] then
            seen[story] = true
            list[#list + 1] = story
        end
    end
    table.sort(list, byName)
    return list
end

-- Quests a creature hands out and takes back, in the active data mode.
function Lore.PartnerQuests(creatureID)
    local given, ended = {}, {}
    for questID, quest in pairs(quests()) do
        if quest.g == creatureID then
            given[#given + 1] = questID
        end
        if quest.e == creatureID then
            ended[#ended + 1] = questID
        end
    end
    table.sort(given)
    table.sort(ended)
    return given, ended
end

-- Corrections ---------------------------------------------------------------

local function changed()
    dirty = true
    ns.DataChanged()
end

function Lore.Rename(key, name)
    local fixes = corrections()
    if not fixes or not key then
        return
    end

    name = Util.Trim(name or "")
    fixes.names[key] = name ~= "" and name or nil
    changed()
end

-- Moves a quest into the story `key`.
function Lore.Move(questID, key)
    local fixes = corrections()
    if not fixes or not key then
        return
    end

    fixes.out[questID] = nil
    fixes.pins[questID] = key
    changed()
end

-- Moves a quest into a new story of the player's own and returns its key.
function Lore.MoveToNew(questID, name)
    local fixes = corrections()
    if not fixes then
        return nil
    end

    local key = "u:" .. fixes.nextStory
    fixes.nextStory = fixes.nextStory + 1
    name = Util.Trim(name or "")
    if name ~= "" then
        fixes.names[key] = name
    end
    Lore.Move(questID, key)
    return key
end

-- Takes a quest out of every story.
function Lore.Remove(questID)
    local fixes = corrections()
    if not fixes then
        return
    end

    fixes.pins[questID] = nil
    fixes.out[questID] = true
    changed()
end

-- Joins the story `key` into `intoKey`.
function Lore.Merge(key, intoKey)
    local fixes = corrections()
    if not fixes or not key or not intoKey or resolveMerged(intoKey) == key then
        return
    end

    fixes.merged[key] = intoKey
    for questID, pinned in pairs(fixes.pins) do
        if pinned == key then
            fixes.pins[questID] = intoKey
        end
    end
    changed()
end

-- A term that should not bind quests together any more.
function Lore.Ignore(termKey)
    local fixes = corrections()
    if not fixes or not termKey then
        return
    end

    fixes.ignore[termKey] = true
    changed()
end

-- Lets a term bind quests together again.
function Lore.Unignore(termKey)
    local fixes = corrections()
    if not fixes or not termKey then
        return
    end

    fixes.ignore[termKey] = nil
    changed()
end

function Lore.IsIgnored(termKey)
    local fixes = corrections()
    return fixes ~= nil and fixes.ignore[termKey] == true
end

-- The weight a term binds quests with, or nil when it is too common, too rare
-- or ignored.
function Lore.Weight(termKey)
    return current().weights[termKey]
end

-- Whether the player moved the quest by hand, and whether they took it out.
function Lore.IsPinned(questID)
    local fixes = corrections()
    return fixes ~= nil and fixes.pins[questID] ~= nil
end

function Lore.IsOut(questID)
    local fixes = corrections()
    return fixes ~= nil and fixes.out[questID] == true
end

-- Gives a quest back to the automatic bundling.
function Lore.Restore(questID)
    local fixes = corrections()
    if not fixes then
        return
    end

    fixes.pins[questID] = nil
    fixes.out[questID] = nil
    changed()
end

-- Forgets every correction of the player.
function Lore.ResetCorrections()
    local fixes = corrections()
    if not fixes then
        return
    end

    for _, key in ipairs({ "names", "pins", "out", "merged", "ignore" }) do
        wipe(fixes[key])
    end
    changed()
end
