#INCLUDE "rwmake.ch"  

/*         
+-------+--------------+---------+---------------------------------+---------+-------------+
|Funcao |  MA261LIN    | Autor:  | DYEGO FIGUEIREDO - CHAUS        | Data:   | 13/04/2015  |
+-------+--------------+---------+---------------------------------+---------+-------------+
|Descricao:   | ExecBlock:	    Mtc050Tree									         |           
 
MA261LIN - Valida movimento de transfer�ncia
 
LOCALIZA��O : Fun��o A241TudOk (Validacao da Inclusao do Movimento - Critica se todo o 
documento esta' Ok) 

EM QUE PONTO : Tem a finalidade de ser utilizado como valida��o da inclus�o do movimento 
pelo usu�rio.
+-------------+-----------------------------------------------------------------------------+
| Uso:        | Modulo Estoque                                                       |
+-------------+-----------------------------------------------------------------------------+
|            ALTERACOES FEITAS DESDE A CRIACAO DO PROGRAMA:                          |
+-------------+-----------+-----------------------------------------------------------------+             
| 05/10/2026  | Fernando Pessoa - TecSistem | Correcao variavel nLinha no aCols (bug)   |
+-------------+-----------+-----------------------------------------------------------------+             
*/                        

*---------------------------------* 
User Function MA261LIN()
*---------------------------------* 
  
Local aArea     := GetArea()                  
Local lRet 		:= .T.
Local nLinha 	:= PARAMIXB[1]   

Local prodOrig     := aScan(aHeader,{|x|UPPER(Alltrim(x[1])) == UPPER("Prod.Orig.")})
Local prodDest     := aScan(aHeader,{|x|UPPER(Alltrim(x[1])) == UPPER("Prod.Destino")})
Local aUser  := PswRet()
  

// Fernando Pessoa - TecSistem - 05/10/2026 - Ajuste n -> nLinha (ParamIXB)
If ! Acols[nLinha][len(aHeader)+1]  //nao pega quando a linha esta deletada
		
/********************************************************
* VALIDA SE PRODUTO DE ORIGEM E O IGUAL AO PRODUTO DE DESTINO
*********************************************************/                                                                  
	/*
	If Acols[n][prodOrig] !=  Acols[n][prodDest] .and. !(aUser[1][1] $ GetMV("MV_XLIBPV"))
	  MsgBox("O produto de origem deve ser o mesmo de destino.","PRODUTO INVALIDO-CARVALHAES:MA261LIN.PRW","STOP")    
	 lRet       := .F.    
	EndIf
	*/
	
EndIf

// validar Almox com suas filiais correspondetes.


RestArea(aArea)     

Return lRet

