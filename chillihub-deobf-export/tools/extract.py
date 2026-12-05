import pathlib, re, sys
s = pathlib.Path("/tmp/stage2.lua").read_text()

# Tokenizer for Lua (Luau-ish)
# Tokens: string, comment, name, number, symbol, keyword
keywords = {"and","break","do","else","elseif","end","false","for","function","goto","if","in","local","nil","not","or","repeat","return","then","true","until","while","continue","export","type"}
# We'll scan char by char, producing tokens with start/end offsets, type, text
tokens=[]
i=0
n=len(s)
while i<n:
    c=s[i]
    if c in " \t\r\n\f\v":
        i+=1; continue
    if c=='-' and i+1<n and s[i+1]=='-':
        # comment
        if i+2<n and s[i+2]=='[':
            # long comment?
            j=i+2
            lvl=0
            while j<n and s[j]=='=':
                lvl+=1; j+=1
            if j<n and s[j]=='[':
                close="]"+"="*lvl+"]"
                end=s.find(close, j+1)
                if end==-1: end=n
                else: end+=len(close)
                tokens.append(('comment', i, end, s[i:end]))
                i=end; continue
        # line comment
        end=s.find("\n", i)
        if end==-1: end=n
        tokens.append(('comment', i, end, s[i:end]))
        i=end; continue
    if c=='"' or c=="'":
        quote=c; j=i+1
        while j<n:
            if s[j]=='\\':
                j+=2; continue
            if s[j]==quote:
                j+=1; break
            if s[j]=='\n':
                break
            j+=1
        tokens.append(('string', i, j, s[i:j]))
        i=j; continue
    if c=='[':
        # long string?
        j=i+1; lvl=0
        while j<n and s[j]=='=':
            lvl+=1; j+=1
        if j<n and s[j]=='[':
            close="]"+"="*lvl+"]"
            end=s.find(close, j+1)
            if end==-1: end=n
            else: end+=len(close)
            tokens.append(('string', i, end, s[i:end]))
            i=end; continue
        # else symbol '['
        tokens.append(('symbol', i, i+1, '[')); i+=1; continue
    if c.isalpha() or c=='_':
        j=i+1
        while j<n and (s[j].isalnum() or s[j]=='_'):
            j+=1
        word=s[i:j]
        typ='keyword' if word in keywords else 'name'
        tokens.append((typ, i, j, word))
        i=j; continue
    if c.isdigit() or (c=='.' and i+1<n and s[i+1].isdigit()):
        j=i
        # crude number
        while j<n and (s[j].isalnum() or s[j] in '._'):
            # stop at .. ?
            if s[j]=='.' and j+1<n and s[j+1]=='.':
                break
            j+=1
        tokens.append(('number', i, j, s[i:j]))
        i=j; continue
    # symbol, multi-char first
    for op in ["...","//=","..=","+=","-=","*=","/=","%=","^=","==","~=","<=",">=","..","//","<<",">>","::","->"]:
        if s.startswith(op, i):
            tokens.append(('symbol', i, i+len(op), op)); i+=len(op); break
    else:
        tokens.append(('symbol', i, i+1, c)); i+=1

print(f"tokens {len(tokens)}", file=sys.stderr)

# Now parse top-level table
# Find "return setmetatable({"
idx = s.find("return setmetatable({")
print("table start", idx, file=sys.stderr)
# token index of that '{'
# Find token starting at idx+len("return setmetatable(")
start_tok = None
for ti,t in enumerate(tokens):
    if t[1]>=idx and t[3]=='{':
        start_tok=ti; break
print("start_tok", start_tok, tokens[start_tok], file=sys.stderr)

# We need to parse entries at depth 1 (inside outer { })
# Track block depth for function/do/if/for/while/repeat etc., and brace/paren/bracket depth
# Simpler: iterate tokens, maintain stack. When we are at outer table depth=1 and block depth=0 and paren/bracket=0, and we see ',' or '{' start, then next tokens are key '=' value.
# Value parsing: if value starts with 'function', consume until matching 'end' (block depth). If '{', consume until matching '}'. If string/number/name chain, consume until ',' at outer level or '}' closing outer.
# We'll implement generic value consumer that tracks nested structures.

def consume_value(ti):
    # ti at first token of value, return index after value (at ',' or '}' token)
    t=tokens[ti]
    if t[3]=='function':
        # consume until matching end: track block depth
        depth=0
        j=ti
        while j < len(tokens):
            txt=tokens[j][3]; typ=tokens[j][0]
            if typ=='keyword':
                if txt in ('function','do','if','for','while'):
                    depth+=1
                elif txt=='repeat':
                    depth+=1
                elif txt=='end':
                    depth-=1
                    if depth==0:
                        return j+1
                elif txt=='until':
                    depth-=1
                    if depth==0:
                        return j+1
            j+=1
        return j
    elif t[3]=='{':
        depth=0; j=ti
        while j < len(tokens):
            txt=tokens[j][3]
            if txt=='{': depth+=1
            elif txt=='}':
                depth-=1
                if depth==0:
                    return j+1
            j+=1
        return j
    else:
        # expression until ',' at depth 0 or '}' closing outer (we need track paren/bracket/brace/function blocks inside expression)
        depth_paren=depth_brack=depth_brace=depth_block=0
        j=ti
        while j < len(tokens):
            txt=tokens[j][3]; typ=tokens[j][0]
            if depth_paren==0 and depth_brack==0 and depth_brace==0 and depth_block==0 and txt in (',','}'):
                return j
            if txt=='(': depth_paren+=1
            elif txt==')': depth_paren-=1
            elif txt=='[': depth_brack+=1
            elif txt==']': depth_brack-=1
            elif txt=='{': depth_brace+=1
            elif txt=='}': depth_brace-=1
            elif typ=='keyword' and txt in ('function','do','if','for','while','repeat'):
                depth_block+=1
            elif typ=='keyword' and txt in ('end','until'):
                depth_block-=1
            j+=1
        return j

entries=[]
ti=start_tok+1
while ti < len(tokens):
    t=tokens[ti]
    if t[3]=='}':
        print("outer table end at token", ti, t, file=sys.stderr)
        break
    if t[3]==',':
        ti+=1; continue
    # parse key: could be [number], [string], name, etc., followed by '='
    key_start=ti
    # find '='
    # key tokens until '='
    j=ti
    while j < len(tokens) and tokens[j][3]!='=':
        j+=1
        if j-ti>10:
            break
    if j>=len(tokens) or tokens[j][3]!='=':
        print("parse error at", ti, tokens[ti:ti+10], file=sys.stderr); break
    key_text=s[tokens[key_start][1]:tokens[j][1]].strip()
    val_start=j+1
    val_end=consume_value(val_start)
    val_text_start=tokens[val_start][1]
    val_text_end=tokens[val_end-1][2]
    entries.append((key_text, val_start, val_end, val_text_start, val_text_end))
    ti=val_end

print(f"entries {len(entries)}", file=sys.stderr)
for k,vs,ve,ts,te in entries:
    print(k, ts, te, te-ts, s[ts:ts+80].replace("\n"," "), file=sys.stderr)

# Save entries info
import json, pathlib as pl
pl.Path("/tmp/entries.json").write_text(json.dumps(entries))
# Extract wanted
wanted={"[62]":"/tmp/chunk62.lua","[5]":"/tmp/chunk5.lua","[27]":"/tmp/chunk27.lua"}
for k,vs,ve,ts,te in entries:
    if k in wanted:
        txt=s[ts:te]
        pl.Path(wanted[k]).write_text(txt)
        print(f"saved {k} len {len(txt)} to {wanted[k]}", file=sys.stderr)
