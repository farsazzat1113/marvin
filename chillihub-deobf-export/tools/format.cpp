#include "Luau/PrettyPrinter.h"
#include <fstream>
#include <iostream>
#include <string>
int main(int argc, char** argv){
 if(argc<2) return 1;
 std::ifstream f(argv[1], std::ios::binary);
 std::string src((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
 auto res = Luau::prettyPrint(src);
 if(!res.parseError.empty()){ std::cerr<<"parse error: "<<res.parseError<<"\n"; return 1; }
 std::cout<<res.code;
 return 0;
}
