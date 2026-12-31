# Prints what each runner sees in one failing test and in a small page with offsets.
import sys, os
app, out = sys.argv[1], sys.argv[2]
rel = "packages/ChatListUI/Sources/ChatListUI/Loom/chatlist.list.test.loom"
path = app + "/" + rel
src = open(path).read()
start = src.index('test "a skin that gives a forum row only its height')
end = src.index('\ntest ', start + 10)
block = src[start:end]
expect = next(l for l in block.split("\n") if "+ 37" in l)
shown = '[element("topic-plate-forum").frame, element("forum").frame, element("topic-preview-forum").frame, element("avatar-forum").frame]'
probes = [("frames", shown), ("tokens", '[tokens.chatRowHeight, tokens.chatRowForumHeight, tokens.chatRowTextTop, tokens.chatRowTopicPitch, viewportWidth]')]
extra = "".join('\ntest "probe %s" {%s}\n' % (n, block[block.index("{") + 1:block.rindex("}")].replace(expect, "    expect(%s == [])" % what)) for n, what in probes)
open(path, "w").write(src + extra)
os.makedirs(out, exist_ok=True)
A = 'Rect().fill("red").frame(width: 10, height: 10)'
page = '''ZStack(alignment: .topLeading) {
    ZStack(alignment: .topLeading) { %s.offset(y: 3).id("own") }
    ZStack(alignment: .topLeading) { %s.id("parent") }.offset(x: 40, y: 5)
    ZStack(alignment: .topLeading) { %s.id("filled") }.offset(x: 40, y: 5).fillWidth().fillHeight()
}.frame(width: 300, height: 100)
''' % (A, A, A)
open(out + "/p.loom", "w").write(page)
open(out + "/p.test.loom", "w").write("".join('test "probe %s" {\n    expect(element("%s").frame == [])\n}\n\n' % (n, n) for n in ("own", "parent", "filled")))
open(out + "/app.list", "w").write(rel + "\n")
open(out + "/min.list", "w").write("p.test.loom\n")
