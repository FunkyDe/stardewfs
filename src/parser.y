%{
#include <stdio.h>
#include <stdlib.h>
#include <stdbool.h>
#include <math.h>
#include "parser.h"

int yylex(); // A function that is to be generated and provided by flex,
             // which returns a next token when called repeatedly.
void yyerror(const char *p) { fprintf(stderr, "error: %s\n", p); fflush(stderr); }

%}

%union {
    double val;
    char *tag;
}

%start prog

%token OPENTAG CLOSETAG
%token <val> NUM

// TODO define save grammar
%%

prog:
    NUM
    ;

%%

// TODO Parsing function(s)
void do_nothing() {
    printf("lol, lmao even\n");
    return;
}

