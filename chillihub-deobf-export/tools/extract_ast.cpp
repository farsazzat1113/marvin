#include "Luau/Parser.h"
#include "Luau/Ast.h"
#include <cstdio>
#include <string>
#include <fstream>
using namespace Luau;
int main(int argc, char** argv){
 if(argc<2) return 1;
 std::ifstream f(argv[1], std::ios::binary);
 std::string src((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
 Allocator alloc; AstNameTable names(alloc); ParseOptions opts;
 auto result = Parser::parse(src.data(), src.size(), names, alloc, opts);
 if(!result.root){fprintf(stderr,"parse failed\n"); return 1;}
 auto* block=result.root; AstStatReturn* ret=nullptr;
 for(size_t i=0;i<block->body.size;i++){ auto* s=block->body.data[i]; if(auto* r=s->as<AstStatReturn>()) ret=r; }
 if(!ret) return 1;
 auto* expr = ret->list.data[0];
 printf("top expr class %d\n", expr->classIndex);
 auto* call = expr->as<AstExprCall>();
 if(!call){printf("not call\n"); return 1;}
 printf("call func class %d args %zu\n", call->func->classIndex, call->args.size);
 AstExprTable* tbl=nullptr;
 // try func as indexname
 if(auto* idx = call->func->as<AstExprIndexName>()){
   printf("indexname %s expr class %d\n", idx->index.value, idx->expr->classIndex);
   if(auto* inner = idx->expr->as<AstExprCall>()){
     printf("inner call args %zu\n", inner->args.size);
     tbl = inner->args.data[0]->as<AstExprTable>();
   }
 } else if(auto* idx = call->func->as<AstExprIndexExpr>()){
   printf("indexexpr\n");
 }
 if(!tbl){ // maybe direct
   tbl = call->args.data[0]->as<AstExprTable>();
 }
 if(!tbl){printf("no table\n"); return 1;}
 printf("items %zu\n", tbl->items.size);
 for(size_t i=0;i<tbl->items.size;i++){
   auto &it=tbl->items.data[i]; std::string key;
   if(it.key){
     if(auto* ks=it.key->as<AstExprConstantString>()) key=std::string("str:")+std::string(ks->value.data, ks->value.size);
     else if(auto* kn=it.key->as<AstExprConstantNumber>()) key=std::string("num:")+std::to_string(kn->value);
     else key="keytype";
   } else key="list";
   auto loc=it.value->location;
   printf("%zu\t%s\t%d\t%d\n", i, key.c_str(), loc.begin.column, loc.end.column);
 }
 return 0;
}
