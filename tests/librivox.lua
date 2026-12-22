local root = arg[1]
local LV = dofile(root .. "/audio/librivox.koplugin/lv.lua")
local url = LV.searchUrl('  pride "and" prejudice ')
assert(url:find("collection%%3Alibrivoxaudio"), url)
assert(not url:find("%%22"), "quotes must be dropped")
assert(not pcall(LV.searchUrl, "   "))
local books = LV.parseSearch({ response = { docs = {
    { identifier = "pride_and_prejudice_librivox", title = "Pride and Prejudice", creator = { "Jane Austen" }, runtime = "13:06:44" },
    { identifier = "../evil", title = "x" },
} } })
assert(#books == 1 and books[1].author == "Jane Austen")
local files, kind, total = LV.chooseFiles({ files = {
    { name = "PrideAndPrejudicePart2_librivox.m4b", format = "Audiobook", size = "200" },
    { name = "PrideAndPrejudicePart10_librivox.m4b", format = "Audiobook", size = "50" },
    { name = "PrideAndPrejudicePart1_librivox.m4b", format = "Audiobook", size = "100" },
    { name = "pride_01_austen_64kb.mp3", format = "64Kbps MP3", size = "9" },
    { name = "sub/evil.m4b", format = "Audiobook", size = "1" },
} })
assert(kind == "m4b" and #files == 3 and total == 350)
assert(files[1].name:find("Part1_") and files[2].name:find("Part2_") and files[3].name:find("Part10_"), "natural order")
local d, dir = LV.destinations("/mnt/us/audiobooks", books[1], files, kind)
assert(dir == "/mnt/us/audiobooks/Pride and Prejudice - Jane Austen")
assert(d[1].path == dir .. "/Pride and Prejudice - Jane Austen - Part 1.m4b", d[1].path)
local one = LV.destinations("/mnt/us/audiobooks", books[1], { files[1] }, "m4b")
assert(one[1].path == "/mnt/us/audiobooks/Pride and Prejudice - Jane Austen.m4b")
local mp3 = LV.chooseFiles({ files = { { name = "b_02_64kb.mp3", format = "64Kbps MP3" }, { name = "b_01_64kb.mp3", format = "64Kbps MP3" } } })
assert(#mp3 == 2 and mp3[1].name == "b_01_64kb.mp3")
assert(LV.safeName('a/b:c?"d"') == "a_b_c__d_")
assert(LV.downloadUrl("x y", "A B.m4b") == "https://archive.org/download/x%20y/A%20B.m4b")
print("PASS librivox helpers")
