#INCLUDE "PROTHEUS.CH"
#include "Rwmake.ch"
#INCLUDE "FWMVCDEF.CH"
#INCLUDE "FWMBROWSE.CH"
#INCLUDE "TOPCONN.CH"
#INCLUDE "TBICONN.CH"

/*
+-------+--------------+---------+---------------------------+---------+-------------+
|Funcao |  Mt290Sd3    | Autor:  | Rodrigo Carvalhaes        | Data:   | 13/06/2010  |
+-------+--------------+---------+---------------------------+---------+-------------+
|Descricao:   | ExecBlock:	    Mt290Sd3  									         |
LOCALIZA��O : Localizado na grava��o dos movimentos de origem na fun��o A261GRAVA( ).

EM QUE PONTO : E chamado na gravacao de cada registro de transfer�ncia de origem no SD3.
Pode ser utilizado para atualizar campos ou arquivos no momento da gravacao e antes de executar a contabiliza��o do movimento.
+-------------+----------------------------------------------------------------------+
| Uso:        | Modulo Faturamento                                                   |
+-------------+----------------------------------------------------------------------+
|            ALTERACOES FEITAS DESDE A CRIACAO DO PROGRAMA:                          |
+-------------+-----------+----------------------------------------------------------+
| 05/10/2026  | Fernando Pessoa - TecSistem | M261D3O: grava D3_HAWB (Transf. Import.) |
|             |                             | MA261D3: remove justificativa; D3_HAWB   |
+-------------+-----------+----------------------------------------------------------+
*/

*---------------------------------*
User Function M261D3O()
*---------------------------------*

Local nPosAcols := ParamIXB    // Registro do aCols que esta sendo processado

// Coloca a hora que a movimentacao foi feita.
SD3->D3_CRVTIME := Time()

// Fernando Pessoa - TecSistem - 05/10/2026 - Replica D1_CONHEC em D3_HAWB (MT261IMP)
If SD3->(FieldPos("D3_HAWB")) > 0 .And. !Empty(U_MT261GetHAWB())
	SD3->D3_HAWB := PadR(U_MT261GetHAWB(), TamSX3("D3_HAWB")[1])
EndIf

// Fernando Pessoa - TecSistem - 16/10/2026 - DA_XTRANSF = S na SDA ao gravar a origem
U_MT261Marc()

Return Nil


User Function MA261D3()

	// Fernando Pessoa - TecSistem - 05/10/2026 - Justificativa de troca de armazem removida
	// Fernando Pessoa - TecSistem - 05/10/2026 - Replica D3_HAWB nos movimentos SD3
	If SD3->(FieldPos("D3_HAWB")) > 0 .And. !Empty(U_MT261GetHAWB())
		RecLock("SD3", .F.)
		SD3->D3_HAWB := PadR(U_MT261GetHAWB(), TamSX3("D3_HAWB")[1])
		MsUnLock()
	EndIf

Return
