%{
#include <stdio.h>
#include <stdlib.h>
#include "parser.tab.h"  /* We want the tokens defined in calc2.y. */
%}

%option noyywrap
%option nounput
%option noinput

%%

"<?xml version=\"1.0\"?>"   { /* ignore header */ }
-?[0-9]+                    { yylval.val = atoi(yytext); return NUM; }
"<"[^/\n].*">"              { return OPENTAG; }
"</".*">"                   { yylval.tag = yytext; return CLOSETAG; }
[ \t\r]+                    { /* Ignore white characters. */ }
.                           { fprintf(stderr, "Invalid token:%s\n", yytext); fflush(stderr); exit(1); }

%%

