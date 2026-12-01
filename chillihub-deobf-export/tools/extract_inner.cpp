#include "Luau/Parser.h"
#include "Luau/Ast.h"
#include <cstdio>
#include <string>
#include <fstream>
using namespace Luau;
AstExprFunction* innermost(AstExprFunction* fn){
  while(true){
    if(fn->body->body.size==0) return fn;
    auto* s=fn->body->body.data[fn->body->body.size-1];
    auto* r=s->as<AstStatReturn>();
    if(!r || r->list.size!=1) return fn;
    auto* inner=r->list.data[0]->as<AstExprFunction>();
    if(!inner) return fn;
    fn=inner;
  }
}
int main(int argc, char** argv){
 if(argc<2) return 1;
 std::ifstream f(argv[1], std::ios::binary);
 std::string src((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
 Allocator alloc; AstNameTable names(alloc); ParseOptions opts;
 auto result = Parser::parse(src.data(), src.size(), names, alloc, opts);
 if(!result.root) return 1;
 auto* block=result.root; AstStatReturn* ret=nullptr;
 for(size_t i=0;i<block->body.size;i++){ auto* s=block->body.data[i]; if(auto* r=s->as<AstStatReturn>()) ret=r; }
 auto* call = ret->list.data[0]->as<AstExprCall>();
 AstExprTable* tbl=nullptr;
 if(auto* idx = call->func->as<AstExprIndexName>()){
   if(auto* inner = idx->expr->as<AstExprCall>()) tbl = inner->args.data[0]->as<AstExprTable>();
 }
 if(!tbl) return 1;
 for(size_t i=0;i<tbl->items.size;i++){
   auto &it=tbl->items.data[i]; std::string key;
   if(it.key){
     if(auto* ks=it.key->as<AstExprConstantString>()) key=std::string("str:")+std::string(ks->value.data, ks->value.size);
     else if(auto* kn=it.key->as<AstExprConstantNumber>()) key=std::string("num:")+std::to_string(kn->value);
     else key="keytype";
   } else key="list";
   auto loc=it.value->location;
   int inner_b=loc.begin.column, inner_e=loc.end.column;
   if(auto* fn=it.value->as<AstExprFunction>()){
     auto* inner=innermost(fn);
     // body location: first to last statement in inner->body
     if(inner->body->body.size>0){
       auto* first=inner->body->body.data[0];
       auto* last=inner->body->body.data[inner->body->body.size-1];
       inner_b=first->location.begin.column;
       inner_e=last->location.end.column;
     }
   }
   printf("%zu\t%s\t%d\t%d\t%d\t%d\n", i, key.c_str(), loc.begin.column, loc.end.column, inner_b, inner_e);
 }
 return 0;
}
