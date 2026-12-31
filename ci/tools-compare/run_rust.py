import subprocess,json,concurrent.futures,os,sys
tool,root,listing,out,prof,repo=sys.argv[1:]
def run(f):
    try:
        p=subprocess.run([tool,"test",os.path.join(root,f),"--profile",prof,"--repo",repo,"--json"],capture_output=True,text=True,timeout=300)
        j=json.loads(p.stdout)
        if "tests" not in j: return [(f,"#file","fail",str(j.get("error",p.stdout))[:600])]
        return [(f,t["name"],"fail" if t.get("error") else "pass",(t.get("error") or "")) for t in j["tests"]]
    except Exception as e:
        return [(f,"#file","fail","runner: "+str(e)[:300])]
with concurrent.futures.ThreadPoolExecutor(os.cpu_count() or 4) as ex:
    rows=[r for rs in ex.map(run,open(listing).read().split()) for r in rs]
open(out,"w").write("".join("\t".join(x.replace("\n"," ").replace("\t"," ") for x in r)+"\n" for r in rows))
print(len(rows),"tests,",sum(r[2]=="pass" for r in rows),"pass")
