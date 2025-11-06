package buffer_pkgs;

    typedef enum logic [3:0] {NA, ADD, SUB, ANDD, ORR, RSHIFT, LSHIFT, SLTIU} ALUCTRL;
    typedef enum logic [3:0] {NOFUNC, ALU, MEM} FUNCU;
    typedef enum logic {BHW, WORD} MEMDATATYPE;
    typedef enum logic {STORE, LOAD} LOADSTORE;

    typedef struct packed { //just datatype
        logic [31:0] instr;
        logic [31:0] pc;
    } fetch_t;

    typedef struct packed {
        logic [31:0] pc;
        logic [4:0] rs1;
        logic rs1Used;
        logic [4:0] rs2;
        logic rs2Used;
        logic [4:0] rd;
        logic rdUsed;
        logic [31:0] imm;
        logic immUsed;
        logic spec; //for speculative instructions
        logic lsType; //1 = load/store word, 0 = load byte unsigned/store halfword
        logic loadStore; //1 = load, 0 = store
        logic branch;
        logic jump;
        
        //change size as needed
        logic [3:0] aluop; //change if more than 15 diff alu instructions 
        logic [3:0] funcU; //change if more than 15 diff func u's 
                
    } decode_t;

endpackage