%{

#include "Table_des_symboles.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern int yylex();
extern int yyparse();

void yyerror (char* s) {
  fprintf(stderr, "Erreur syntaxique : %s\n", s);
  exit(EXIT_FAILURE);
  }
		
 int depth=0; // block depth

 /* Gestion des fonctions */
#define MAX_ARGS 10
#define MAX_CALL_DEPTH 100

char *current_function_name = NULL;
int current_function_type = 0;
int current_function_args = 0;

/* Types des paramètres de la fonction en cours */
int function_arg_types[MAX_ARGS];

/* Gestion des appels imbriqués */
char *call_function[MAX_CALL_DEPTH];
int call_expected[MAX_CALL_DEPTH];
int call_seen[MAX_CALL_DEPTH];
int call_depth = 0;

/* Type de la derniere expression evaluee dans le programme principal */
int main_last_type = 0;

/* Informations sur les paramètres */ 
char *function_arg_names[MAX_ARGS];

char * start_main=  
"int main() {\n\
/* Starting (main) program target PCode */\n";
    
  char * end_main=  
"\n\
/* Stoping (main) program target PCode */\n\
return stack[sp-1].int_value;\n\
}\n";  

%}

%union { 
  struct ATTRIBUTE * symbol_value;
  char * string_value;
  int int_value;
  float float_value;
  int type_value;
  int label_value;
  int offset_value;
}

%token <int_value> NUM
%token <float_value> DEC

%token PRG FUN VAR BIN BOUT AFF CLN DOT

%token INT FLOAT VOID

%token <string_value> ID
%token PO PF PV VIR
%token <label_value> IF ELSE WHILE

%token <label_value> AND OR NOT DIFF EQUAL SUP INF
%token PLUS MOINS STAR DIV
%token ARR

%nonassoc IFX
%left OR                       // higher priority on ||
%left AND                      // higher priority on &&
%left DIFF EQUAL SUP INF       // higher priority on comparison
%left PLUS MOINS               // higher priority on + - 
%left STAR DIV                 // higher priority on * /
%left DOT ARR                  // higher priority on . and -> 
%nonassoc UNA                  // highest priority on unary operator
%nonassoc ELSE


%{
char * type2string (int c) {
  switch (c)
    {
    case INT:
      return("int");
    case FLOAT:
      return("float");
    case VOID:
      return("void");
    default:
      return("type error");
    }  
};

  
%}

%{


// Fonction pour la Gestion/vérification/conversions de types

int binop(int $1, int $3, char* opI, char* opF){

  // Vérification des types 
  if(($1 != INT && $1 != FLOAT) || ($3 != INT && $3 != FLOAT)){
    yyerror("Types inconnu");
  }

  // cas 1 : les deux opérandes sont des entiers 
  if($1 == INT && $3 == INT) {
    printf("%s\n",opI);
    return INT;

  }
  // cas 2 : les deux opérandes sont des réels    
  else if($1 == FLOAT && $3 == FLOAT) {
    printf("%s\n",opF);
    return FLOAT;
  }
  // cas 3 : les deux opérandes sont de types différents  
  else if ($1 == INT && $3 == FLOAT){
    printf("I2F1\n");
    printf("%s\n",opF);
    return FLOAT;
  } else {
    printf("I2F2\n");
    printf("%s\n",opF);
    return FLOAT;
  }
}
%}

// Gestion des offsets des variables

%{
// Compteur offset de variables globales,
int global_offset = 0;
#define MAX_BLOCK_DEPTH 256

// Chaque profondeur possède son propre compteur d'offsets
int local_offset[MAX_BLOCK_DEPTH] = {0};

// Nombre de variables déclarées à chaque profondeur
int local_count[MAX_BLOCK_DEPTH] = {0};

%}

// Gestion des conditions

%{
  int label_counter = 0;
  int new_label(){
    return label_counter ++;
  }
%}

// Fonction de comparaion

%{

  int compareop(int left_type, int right_type, char* opI, char* opF){
    if((left_type != INT && left_type != FLOAT) || (right_type != INT && right_type != FLOAT)) {
      yyerror("Types incompatibles dans une comparaison");
    }

    if (left_type == INT && right_type == INT){
      printf("%s\n",opI);
    }else{
      if(left_type == INT){
        printf("I2F1 // converting first arg to float \n");
      }
       if(right_type == INT){
        printf("I2F2 // converting second arg to float \n");
      }
      printf("%s\n",opF);
    }
    return INT;
  }

%}

%{
// Entrée dans un sous-bloc
void enter_local_block() {

    if (depth + 1 >= MAX_BLOCK_DEPTH) {
        yyerror("Imbrication de blocs trop profonde");
    }

    printf("\n // Entering standalone block at depth %d\n", depth + 1);

    printf("SAVEBP\n");

    depth++;

    local_offset[depth] = 1;
    local_count[depth] = 0;
}


// Sortie d'un sous-bloc
void leave_local_block() {

    int leaving_depth = depth;

    printf("RESTOREBP\n");

    printf("//Exiting stand alone block at depth %d\n", leaving_depth);

    if (local_count[leaving_depth] > 0) {
        printf("// removing variable(s) in TDS at depth %d\n", leaving_depth);

        remove_local_symbol(leaving_depth);
    }

    local_offset[leaving_depth] = 0;
    local_count[leaving_depth] = 0;

    depth--;
}

// Accéder aux variables locales et globales : Générer l'adresse d'une variable selon sa profondeur
void emit_variable_address(attribute a) {

    int i;

    printf("LOADBP");

    if (depth > a->depth) {
        printf(" // accessing non local variable from a stand alone block\n");
    } else {
        printf(" // load current BP address\n");
    }

    for (i = 0; i < depth - a->depth; i++) {
        printf("LOAD // access upper block\n");
    }

    printf("SHIFT(%d) // apply offset %d\n", a->offset, a->offset);
}

/* Enregistrement des paramètres */
void add_function_argument(char *name, int type) {
    if (current_function_args >= MAX_ARGS)
        yyerror("Trop d'arguments");

    if (type == VOID)
        yyerror("Un argument ne peut pas etre void");

    function_arg_names[current_function_args] = name;
    function_arg_types[current_function_args] = type;
    current_function_args++;
}

/* Début de la définition d'une fonction */
void begin_function(char *name, int return_type) {
    int i;
    attribute f;

    f = make_symbol_attribute(return_type, 0, 0);

    f->nb_arg = current_function_args == 0 ? 1 : current_function_args;

    for (i = 0; i < MAX_ARGS; i++)
        f->type_args[i] = VOID;

    for (i = 0; i < current_function_args; i++)
        f->type_args[i] = function_arg_types[i];

    set_symbol_attribute(name, f);

    current_function_name = name;
    current_function_type = return_type;

    printf("\nvoid call_%s(){\n", name);

    /* Les paramètres sont à des offsets négatifs */
    depth = 1;
    local_offset[1] = 1;
    local_count[1] = 0;

    for (i = 0; i < current_function_args; i++) {
        int offset = i - current_function_args;
        attribute a;

        a = make_symbol_attribute(function_arg_types[i], offset, 1);
        set_symbol_attribute(function_arg_names[i], a);
    }
}

/* Fin de la définition d'une fonction */
void end_function(void) {
    printf("}// Stop compiling function\n\n");

    remove_local_symbol(1);

    depth = 0;
    local_offset[1] = 0;
    local_count[1] = 0;
    current_function_name = NULL;
    current_function_args = 0;
}

%}

%start prog  

// liste de tous les non terminaux dont vous voulez manipuler l'attribut
%type <type_value> type exp typename app
%type <string_value> fun_head fun_name fid
%type <label_value> bool_cond else while while_cond
//


 /* Attention, la rêgle de calcul par défaut $$=$1 
    peut créer des demandes/erreurs de type d'attribut */

%%

 // I. Programme (top level)

prog : prog_head prog_body;

prog_head : PRG ID PV
;

prog_body : opt_funs{
            printf("%s\n",start_main);
          }
            opt_vars BIN inst_list BOUT DOT {
              printf("\n/* Stoping (main) program target PCode */\n");
              if (main_last_type == FLOAT)
                printf("return (int) stack[sp-1].float_value; // float -> int\n");
              else
                printf("return stack[sp-1].int_value;\n");
              printf("}\n");
            }
;

// II. Declarations de variables

opt_vars : var decl_list
|
;

var: VAR // ici on entre dans des declarations de variables
;

decl_list : decl_list decl   {} 
| decl                       {}
;

decl : ID CLN type PV {
    attribute a;
    int offset;

    // Déclaration d'une variable globale
    if (depth == 0) {

        offset = global_offset;
        global_offset++;

    }

    // Déclaration d'une variable locale
    else {

        offset = local_offset[depth];
        local_offset[depth]++;
        local_count[depth]++;
    }


    a = make_symbol_attribute($3, offset, depth);
  
    set_symbol_attribute($1, a);

    if ($3 == INT) {
      printf("// Declare variable %s of type int with offset %d at depth %d\n",$1, offset, depth);
      printf("LOADI(0) // initial integer value for %s\n", $1);
    }
    else if ($3 == FLOAT) {
      printf("// Declare variable %s of type float with offset %d at depth %d\n",$1, offset, depth);
      printf("LOADF(0.0) // initial float value for %s\n", $1);
    }
};

type
: typename                     {$$ = $1;}
;

typename
: INT                          {$$=INT;}
| FLOAT                        {$$=FLOAT;}
| VOID                         {$$=VOID;}
;


// III. Déclarations de functions

opt_funs : opt_funs function
| {printf("/* (Optionnal) functions' target PCode */\n\n");}
;

function : fun_head fun_body {
  end_function();
}
;

fun_head : fun fun_name opt_arg CLN type {
  begin_function($2, $5);
  $$ = $2;
}
;

fun : FUN {
    current_function_args = 0;
}
| ID {
    if (strcmp($1, "function") != 0)
        yyerror("syntax error");
    current_function_args = 0;
}
;

fun_name : ID {
  $$ = $1;
}
;

opt_arg : PO arg_list PF
        | PO PF
        | ;

arg_list : arg vir arg_list
	   // récursion droite pour numéroter les paramètres du dernier au premier
| arg

arg : ID CLN type              {
  add_function_argument($1, $3);
}
;

vir : VIR                      {}
;

fun_body : opt_vars BIN inst_list BOUT PV    {}
;

// IV. Instructions


inst_list: inst_list inst PV   {} 
| inst PV                      {}
;

     // chaque instruction se termine par ";" contrairement au langage C

inst:{
        enter_local_block();
     }
opt_vars block_begin inst_list block_end   {}
| aff                         {}
| ret                         {}
| cond                        {}
| loop                        {}
;

// Entrée et sortie explicite d'un bloc

block_begin : BIN {}
;
// entrée dans un sous-bloc

block_end : BOUT {
  leave_local_block();
}
;
// sortie d'un sous-bloc


// IV.1 Affectations

aff : ID AFF exp {
    attribute a;

    /* Cas particulier : affectation à la fonction = valeur de retour */
    if (current_function_name != NULL &&
        strcmp($1, current_function_name) == 0) {

        int return_offset = -(current_function_args + 1);

        if ($3 != current_function_type)
            yyerror("Type de retour incompatible");

        printf("\n// loading %s adress (left value) in stack\n", $1);
        printf("LOADBP // load current BP address\n");
        printf("SHIFT(%d) // apply offset %d\n", return_offset, return_offset);
        printf("STORE // storing return value\n");
    }
    else {
        a = get_symbol_attribute($1);

        if (a == NULL)
            yyerror("Variable non declaree");

        if (a->type == INT && $3 == FLOAT)
            yyerror("Impossible d'affecter un float à un int");

        if (a->type == FLOAT && $3 == INT)
            printf("I2F2\n");

        printf("\n// loading %s adress (left value) in stack\n", $1);
        emit_variable_address(a);
        printf("STORE // storing variable value\n");

        if (current_function_name == NULL) {
          main_last_type = INT;
        }

        
    }
  } 
;

// IV.2. Conditionelles
//           N.B. ces rêgles génèrent un conflit déclage reduction
//           qui est résolu comme on le souhaite par un décalage (shift)
//           avec ELSE en entrée (voir y.output)

cond :
if bool_cond inst  elsop       {
  printf("// Fin conditionelle %d\n", $2);
}
;

elsop : else inst              {
  printf("End_%d:\n", $1);
}
|%prec IFX   {
  printf("False_%d:\n", $<label_value>-1);
} // juste un "truc" pour éviter le message de conflit shift / reduce
;

bool_cond : PO exp PF         {
  if($2 != INT) {
    yyerror("La condition doit etre booleene");
  }

  //Génerer un numero de condition 
  $$ = new_label();

  printf("\n// Debut conditionelle %d\n", $$);
  printf("IFN(False_%d)\n", $$);
  printf("// la condition %d est vraie\n", $$);

}
;

if : IF                       {}
;

else : ELSE                   {
  $$ = $<label_value>-1;

  printf("GOTO(End_%d)\n", $$);
  printf("False_%d:\n", $$);
  printf("// la condition %d est fausse\n", $$);

}
;

// IV.3. Iterations

loop : while while_cond inst  {
  printf("GOTO(StartLoop_%d)\n", $1);
  printf("//Fin boucle while %d\n", $1);
  printf("EndLoop_%d:\n", $1);

}
;

while_cond : PO exp PF        {
  if($2 != INT) {
    yyerror("La condition doit etre booleene");
  }

  printf("IFN(EndLoop_%d)\n", $<label_value>0);
};

while : WHILE                 {

  $$ = new_label();

  printf("StartLoop_%d: // chargement condition boucle while %d\n",$$, $$);
}
;

// IV.4. Valeur

ret : exp {
    int offset;
    int i;

    if (current_function_name == NULL)
        main_last_type = $1;

    if (current_function_name != NULL) {

        if ($1 != current_function_type)
            yyerror("Type de retour incompatible");

        /* Emplacement réservé pour la valeur de retour */
        offset = -(current_function_args + 1);

        printf("LOADBP\n");
        printf("SHIFT(%d)\n", offset);
        printf("STORE // sauvegarde de la valeur de retour\n");

        /* Restaurer les blocs imbriqués avant de quitter la fonction */
        for (i = depth; i > 1; i--)
            printf("RESTOREBP\n");

        printf("return;\n");
    } 
}
;



// V. Expressions

exp
// V.1 Exp. arithmetiques
: MOINS exp %prec UNA         {
    if($2 == INT) {
      printf("MINUSI\n");
    }else if($2 == FLOAT){
      printf("MINUSF\n");
    }
    $$ = $2;
}
         // -x + y lue comme (- x) + y  et pas - (x + y)
| exp PLUS exp {
  $$ = binop($1,$3,"ADDI","ADDF");

}
| exp MOINS exp               {
   $$ = binop($1,$3,"SUBI","SUBF");
}
| exp STAR exp                {
   $$ = binop($1,$3,"MULTI","MULTF");
}
| exp DIV exp                 {
    $$ = binop($1,$3,"DIVI","DIVF");
}
| PO exp PF                   {
  $$ =$2;
}
| ID                          {
  attribute a = get_symbol_attribute($1);

  if (a == NULL)
    yyerror("Variable non declaree");

  printf("// loading %s adress (left value) in stack\n", $1);
  emit_variable_address(a);
  printf("LOAD // loading %s (right) value on stack\n", $1);
  $$ = a->type;
}
| app                         {
  $$ = $1;
}
| NUM                         {
    printf("LOADI(%d)\n",$1);
    $$ = INT;
}
| DEC                         {
    printf("LOADF(%f)\n",$1);
    $$ = FLOAT;
}


// V.2. Booléens

| NOT exp %prec UNA           {
  if ($2 != INT)
    yyerror("NOT : operande invalide");

  printf("NOT\n");
  $$ = INT;
}
| exp INF exp                 {
  $$ = compareop($1,$3,"LTI","LTF");
}
| exp SUP exp                 {
  $$ = compareop($1,$3,"GTI","GTF");
}
| exp EQUAL exp               {
  $$ = compareop($1,$3,"EQI","EQF");
}
| exp DIFF exp                {
  $$ = compareop($1,$3,"NEQI","NEQF");
}
| exp AND exp                 {
  if($1 != INT || $3 !=INT){
    yyerror("AND: operandes invalides\n");
  }
  printf("AND\n");
  $$ = INT;
}
| exp OR exp                  {
    if($1 != INT || $3 != INT){
    yyerror("OR: operandes invalides\n");
  }
  printf("OR\n");
  $$ = INT;
}

;

// V.3 Applications de fonctions


app : fid PO args PF          {
  attribute f = get_function_symbol_attribute($1);
    int index = call_depth - 1;

    if (f == NULL)
        yyerror("Fonction non declaree");

    if (call_seen[index] != call_expected[index])
        yyerror("Nombre d'arguments incorrect");

    printf("SAVEBP\n");
    printf("CALL(call_%s)\n", $1);
    printf("RESTOREBP\n");
    printf("DROP(%d)\n", call_expected[index]);

    $$ = f->type;
    call_depth--;
}
;

fid : ID { 
  attribute f = get_function_symbol_attribute($1);

    if (f == NULL)
        yyerror("Fonction non declaree");

    if (call_depth >= MAX_CALL_DEPTH)
        yyerror("Trop d'appels imbriques");

    call_function[call_depth] = $1;

    if (f->nb_arg == 1 && f->type_args[0] == VOID)
        call_expected[call_depth] = 0;
    else
        call_expected[call_depth] = f->nb_arg;

    call_seen[call_depth] = 0;
    call_depth++;

    if (f->type == INT) {
      printf("// loading default return value for function %s\n", $1);
      printf("LOADI(0)\n");
    } 
    else if (f->type == FLOAT) {
      printf("// loading default return value for function %s\n", $1);
      printf("LOADF(0.0)\n");
    }      
    else
      yyerror("Pour cette version, retour int uniquement");
}
;

args :  arglist{}
    |{}
;

arglist : arglist VIR exp     {
  int index = call_depth - 1;
  attribute f = get_function_symbol_attribute(call_function[index]);

  if (call_seen[index] >= call_expected[index])
    yyerror("Trop d'arguments");

  if ($3 != f->type_args[call_seen[index]])
    yyerror("Type d'argument incompatible");

  call_seen[index]++;
} 
| exp                         {
  int index = call_depth - 1;
  attribute f = get_function_symbol_attribute(call_function[index]);

  if (call_seen[index] >= call_expected[index])
      yyerror("Trop d'arguments");

  if ($1 != f->type_args[call_seen[index]])
      yyerror("Type d'argument incompatible");

  call_seen[index]++;
}
;



%% 
int main () {

  /* Ici on peut ouvrir le fichier source, avec les messages 
     d'erreur usuel si besoin, et rediriger l'entrée standard 
     sur ce fichier pour lancer dessus la compilation.
  */
  
  
printf("#include \"PCode.h\"\n\n");
printf("#include <stdio.h>\n\n");    	 
return yyparse ();

} 
