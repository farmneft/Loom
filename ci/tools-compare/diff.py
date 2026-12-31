import collections,sys,os
def load(p):
    rows={}
    for line in open(p):
        a=line.rstrip("\n").split("\t")
        if len(a)<2 or a[1]=="#start": continue
        a+=[""]*(4-len(a))
        rows[(a[0],a[1])]=(a[2],a[3])
    return rows
folder,runner=sys.argv[1],sys.argv[2]
for name in ("app","loom"):
    s,r=load(f"{folder}/swift-{name}.tsv"),load(f"{folder}/{runner}-{name}.tsv")
    count,diff=collections.Counter(),[]
    for key in sorted(set(s)|set(r)):
        a,b=s.get(key),r.get(key)
        if a is None: kind="swift missing"
        elif b is None: kind="rust missing"
        elif a[0]==b[0]=="pass": kind="both pass"
        elif a[0]==b[0]: kind="both fail same text" if a[1]==b[1] else "both fail different text"
        else: kind="only swift passes" if a[0]=="pass" else f"only {runner} passes"
        count[kind]+=1
        if kind not in ("both pass","both fail same text"):
            diff.append("\t".join([kind,key[0],key[1],(a or ("",""))[1],(b or ("",""))[1]]))
    print(f"===== {name} (swift vs {runner}): swift {len(s)} tests {sum(v[0]=='pass' for v in s.values())} pass; rust {len(r)} tests {sum(v[0]=='pass' for v in r.values())} pass; {dict(count)}")
    open(f"{folder}/diff-{runner}-{name}.tsv","w").write("".join(x+"\n" for x in diff))
    for line in diff[:1500]: print(line[:700])
