-- tools/chatlog/lib.lua — what the three chat log scripts share: the folder outside every repo, its files, words made
-- comparable the addon's own way, and a fingerprint for names. Never loaded by the client and not in the package.
-- How the scripts are run and why: docs/chatlog-rules.md. All of them run from the repo root.
local Lib = {}

--- Every file that may stand in the outside folder. Lib.Clear takes these away and nothing else.
Lib.FILES = {
    mark = "chatlog-extract.txt",         -- says that the folder is this script's to clear
    extract = "extract.tsv",              -- sender's number, channel, text
    names = "names.txt",                  -- the senders' names as fingerprints
    before = "before.tsv",                -- the tags each wording had before the rules changed
    tags = "tags.tsv",
    untagged = "working-untagged.tsv",
    tagged = "working-tagged.tsv",
    sample = "held-sample.tsv",
    labelsA = "labels-a.tsv",
    labelsB = "labels-b.tsv",
}

-- ---------------------------------------------------------------------------------------------
-- THE SHELL
-- ---------------------------------------------------------------------------------------------

function Lib.Quote(s) return "'" .. tostring(s):gsub("'", "'\\''") .. "'" end

--- What a command prints, and whether it went well.
function Lib.Capture(command)
    local pipe = io.popen("{ " .. command .. "\n} 2>/dev/null; echo \"=$?\"")
    if not pipe then return "", false end
    local out = pipe:read("*a")
    pipe:close()
    local body, code = out:match("^(.*)=(%d+)\n$")
    return body or "", code == "0"
end

local function firstLine(command)
    local out, ok = Lib.Capture(command)
    return ok and out:match("^[^\n]*") or nil
end

-- git, deaf to the variables a hook or a caller may have set to point it at some other repo.
local GIT = "env -u GIT_DIR -u GIT_WORK_TREE -u GIT_CEILING_DIRECTORIES GIT_DISCOVERY_ACROSS_FILESYSTEM=1 git "

--- The git command to run in a repo.
function Lib.Git(repo) return GIT .. "-c core.quotePath=false -C " .. Lib.Quote(repo) .. " " end

-- Whether this folder is, or may be, part of a repo; nil when git itself cannot be asked. Only git's plain word that it found
-- none is a no: it also fails on a repo of another owner and on a broken one.
local function inRepo(folder)
    if not firstLine(GIT .. "--version") then return nil end
    local said = Lib.Capture("LC_ALL=C LANGUAGE= " .. Lib.Git(folder) .. "rev-parse --git-dir 2>&1")
    return not said:find("fatal: not a git repository (or any ", 1, true)
end

local MARK = "Made by tools/chatlog/extract.lua, which deletes its files here."

-- Whether the scripts may work in a folder: it is empty, or an extract was made there.
local function isOurs(folder)
    local listed, ok = Lib.Capture("ls -A " .. Lib.Quote(folder))
    if ok and listed == "" then return true end
    local mark = Lib.Read(folder, "mark", 1)
    return mark ~= nil and mark[1] ~= nil and mark[1][1] == MARK
end

--- Make the folder, closed to others, and mark it as one whose files the scripts may delete.
function Lib.Claim(folder)
    os.execute("mkdir -p -m 700 " .. Lib.Quote(folder) .. " && chmod 700 " .. Lib.Quote(folder))
    Lib.Write(folder, "mark", { { MARK } })
end

--- The folder's real path when extracts may be kept there, made if need be; or nil and why not. `log` is the chat log,
--- whose own folder is refused. So is a folder with files in it that no extract was made in.
function Lib.OutsideFolder(folder, log)
    if type(folder) ~= "string" or folder:sub(1, 1) ~= "/" then return nil, "give the outside folder as a full path" end
    -- The nearest folder there is decides before anything is made, so that a refusal leaves nothing behind.
    local near = folder
    while near ~= "/" and not firstLine("cd " .. Lib.Quote(near) .. " && pwd -P") do near = near:match("^(.+)/[^/]*$") or "/" end
    local inside = inRepo(near)
    if inside == nil then return nil, "git is needed to tell whether the folder is in a repo" end
    if inside then return nil, "the outside folder is inside a git repo, or git cannot tell" end
    if firstLine("mkdir -p -m 700 " .. Lib.Quote(folder)) == nil then
        return nil, "the outside folder cannot be made"
    end
    local real = firstLine("cd " .. Lib.Quote(folder) .. " && pwd -P")
    if not real or inRepo(real) ~= false then return nil, "the outside folder is inside a git repo, or git cannot tell" end
    local home = log and firstLine("cd \"$(dirname " .. Lib.Quote(log) .. ")\" && pwd -P")
    if home and (real .. "/"):sub(1, #home + 1) == home .. "/" then return nil, "the outside folder is beside the chat log" end
    if not isOurs(real) then return nil, "the outside folder holds files that are not an extract's; give an empty or a new one" end
    return real
end

-- ---------------------------------------------------------------------------------------------
-- FILES of rows, their fields parted by tabs
-- ---------------------------------------------------------------------------------------------

function Lib.Path(folder, file) return folder .. "/" .. Lib.FILES[file] end

function Lib.Write(folder, file, rows)
    local f = assert(io.open(Lib.Path(folder, file), "wb"), "cannot write " .. Lib.FILES[file])
    for _, row in ipairs(rows) do f:write(table.concat(row, "\t"), "\n") end
    f:close()
end

--- The rows of a file, or nil when it is not there. The last of `fields` fields takes the rest of the line.
function Lib.Read(folder, file, fields)
    local f = io.open(Lib.Path(folder, file), "rb")
    if not f then return nil end
    local rows = {}
    for line in f:lines() do
        local row, rest = {}, line:gsub("\r$", "")
        for i = 1, fields - 1 do
            local field, after = rest:match("^([^\t]*)\t(.*)$")
            if not field then break end
            row[i], rest = field, after
        end
        row[#row + 1] = rest
        rows[#rows + 1] = row
    end
    f:close()
    return rows
end

--- Take the files of a run away, and the folder when nothing else is in it. How many files are left.
function Lib.Clear(folder)
    for _, name in pairs(Lib.FILES) do os.remove(folder .. "/" .. name) end
    local left = tonumber(firstLine("ls -A " .. Lib.Quote(folder) .. " | wc -l")) or 0
    if left == 0 then os.execute("rmdir " .. Lib.Quote(folder) .. " 2>/dev/null") end
    return left
end

--- "--name=value" and "--name" by name, and the rest in order. A name that `known` does not have is an error.
function Lib.Options(args, known)
    local options, rest = {}, {}
    for _, a in ipairs(args) do
        local name, value = a:match("^%-%-([%w%-]+)=?(.*)$")
        if not name then
            rest[#rest + 1] = a
        elseif not known[name] then
            return nil, "no such option: --" .. name
        elseif known[name] == "many" then
            options[name] = options[name] or {}
            table.insert(options[name], value)
        else
            options[name] = value
        end
    end
    return options, rest
end

-- ---------------------------------------------------------------------------------------------
-- WORDS
-- ---------------------------------------------------------------------------------------------

local Clean

--- modules/Clean.lua, which needs nothing of the client.
function Lib.Clean()
    if not Clean then
        local NS = {}
        assert(loadfile("modules/Clean.lua"), "run this from the repo root")("ChatSorter", NS)
        Clean = NS.Clean
    end
    return Clean
end

--- The words of a text in the form the rules see. The table is a new one.
function Lib.Words(text) return Lib.Clean().Text(text).words end

local PRIME = 17592186044399      -- below 2^44, so that a step stays a whole number in a double

--- A number for a text, the same every time, to draw by. A short text can be read back from it: for a name in a file there is
--- Lib.NamePrint.
function Lib.Fingerprint(text)
    local h = 7
    for i = 1, #text do h = (h * 257 + text:byte(i)) % PRIME end
    return string.format("%.0f", h)
end

local P, Q = 67108859, 67108837      -- primes below 2^26, so that a square stays a whole number in a double

--- A fingerprint of a name. Every step squares, so the name cannot be worked out from it. Whoever has a name in mind can still
--- try whether it is that one, so the file of them stays in the private folder.
function Lib.NamePrint(name)
    local a, b = 7919, 104729
    local function step(byte)
        a, b = ((a + byte) * (a + byte) + 12345) % P, ((b + byte * 257) % Q) ^ 2 % Q + a % 1021
    end
    for i = 1, #name do step(name:byte(i)) end
    for i = 1, 4 do step(256 + i) end      -- the last letter goes through as many as the first
    return string.format("%.0f-%.0f", a, b)
end

return Lib
