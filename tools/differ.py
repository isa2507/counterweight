# differ.py папка_сборки список.json : чем сборка отличается от выложенной
import json, sys, hashlib, os
root, live = sys.argv[1], json.load(open(sys.argv[2]))
old = {f['path']: f['sha256'] for f in live}
new = {}
for d, _, fs in os.walk(root):
    for f in fs:
        p = os.path.join(d, f); new[os.path.relpath(p, root)] = hashlib.sha256(open(p, 'rb').read()).hexdigest()
send = sorted(p for p in new if old.get(p) != new[p]); gone = sorted(p for p in old if p not in new)
print('отправить', len(send), 'МБ', round(sum(os.path.getsize(os.path.join(root, p)) for p in send) / 1e6, 1)); print(json.dumps([{'as': p, 'path': os.path.join(root, p)} for p in send])); print('убрать', json.dumps(gone))
