#include "Luau/Ast.h"
using namespace Luau;
int main(){ AstStat* s=nullptr; auto* r=s->as<AstStatReturn>(); return r?1:0; }
