#INCLUDE "RWMAKE.CH"
#INCLUDE "PROTHEUS.CH"
#INCLUDE "TOPCONN.CH"
#INCLUDE "TBICONN.CH"

/*
+-------+--------------+---------+---------------------------+---------+-------------+
|Funcao | EICPO400     | Autor:  | Ricardo Rech              | Data:   | 27/12/2017  |
+-------+--------------+---------+---------------------------+---------+-------------+
|Descricao:   | Grava Local Pedido                                                   |
+-------------+----------------------------------------------------------------------+
| Uso:        | Modulo Easy Import Control                                           |
+-------------+----------------------------------------------------------------------+
|            ALTERACOES FEITAS DESDE A CRIACAO DO PROGRAMA:                          |
+-------------+-----------+----------------------------------------------------------+
|Programador     | Data      | Descricao                                                |
+-------------+-----------+----------------------------------------------------------+ 
Fernando Pessoa  | 03/03/2026 | Preenchimento dos campos W3_ORG_ANU, W3_CRVORG2, 
                                W3_CRVORG3 com as informações do produto utiilizado e
								preenchimento do campo W3_CRVOBS com o mesmo dado da SI (Tabela SW1)
+-------------+-----------+----------------------------------------------------------+
Fernando Pessoa  | 16/12/2026 | Itens anuentes (W3_FLUXO = 1) sem LI passam a ser gravados
                                com W3_FLUXO = 7, para não ficarem pendentes no EICGI401.
                                O fluxo original é guardado no campo customizado W3_XFLUXO.
+-------------+-----------+----------------------------------------------------------+
*/
*---------------------------------*
	User Function EICPO400()
*---------------------------------*
	Local cParam  := IIF(Type("paramixb") == "A" .And. Len(paramixb) > 0, paramixb[1], paramixb)
	Local cProduto
	Local cNumPO

	Do Case
		Case cParam == "AADD_WORK"
			// Inclui campos na Work para o fluxo via SI (Seleção de Itens)
			AAdd(aDBF_Stru, {"W3_ORG_ANU", "C", 50, 0})
			AAdd(aDBF_Stru, {"W3_CRVORG2", "C", 50, 0})
			AAdd(aDBF_Stru, {"W3_CRVORG3", "C", 50, 0})
			AAdd(aDBF_Stru, {"W3_CRVOBS", "C", 50, 0})
			AAdd(aDBF_Stru, {"W3_XOBSP", "C", 50, 0})
			AAdd(aDBF_Stru, {"W3_XFLUXO", "C", 1, 0})  // Fluxo original do item (1=Anuente / 7=Nao Anuente)

		Case cParam == "ADICIONA_WORK"
			// Mesmo para ADICIONA_WORK (outro momento de inclusão na Work)
			AAdd(aDBF_Stru, {"W3_ORG_ANU", "C", 50, 0})
			AAdd(aDBF_Stru, {"W3_CRVORG2", "C", 50, 0})
			AAdd(aDBF_Stru, {"W3_CRVORG3", "C", 50, 0})
			AAdd(aDBF_Stru, {"W3_CRVOBS", "C", 50, 0})
			AAdd(aDBF_Stru, {"W3_XOBSP", "C", 50, 0})
			AAdd(aDBF_Stru, {"W3_XFLUXO", "C", 1, 0})  // Fluxo original do item (1=Anuente / 7=Nao Anuente)

		Case cParam == "ANTES_MARCA_ITEM"
			// Fluxo SI: ao marcar item no grid, preenche Work (e SW3 se disponível)
			EICPO400FllW3()

		Case cParam == "APPEND"
			// Fluxo SI: ao incluir item na Work
			EICPO400FllW3()

		Case cParam == "ANTES_GRAVA_WORK_SW3"
			// Fluxo SI: antes de gravar a Work referente à SW3
			EICPO400FllW3()

		Case cParam == "GRAVA_ITENS_WORK"
			// Fluxo SI: ao gravar itens na Work
			EICPO400FllW3()

		Case cParam == "ANTES_GRAVAR"
			// Cliente: Grava Local Pedido (SC7)
			cQryCMU := "UPDATE SC7010 SET C7_LOCAL='02' WHERE C7_FILIAL='02' AND C7_LOCAL='01' AND C7_QUJE=0 AND D_E_L_E_T_=''"
			TcSqlExec(cQryCMU)

		Case cParam == "ANTES_GRV_POSICAO"
			// Guarda o fluxo original em W3_XFLUXO e força W3_FLUXO = "7" nos itens anuentes
			// sem LI, para que não fiquem pendentes de LI (rotina EICGI401)
			CVFluxoAnu()

			// Capa (SW1) -> Item (SW3): observações
			If Select("SW3") > 0 .And. !SW3->(Eof())
				RecLock("SW3", .F.)

				SW3->W3_CRVOBS := SW1->W1_CRVOBS
				SW3->W3_XOBSP  := SW1->W1_XOBSP

				// Preenche W3_ORG_ANU, W3_CRVORG2 e W3_CRVORG3 com base no cadastro de produtos (SB1)
				cProduto := AllTrim(SW3->W3_COD_I)
				If !Empty(cProduto)
					SB1->(DbSetOrder(1))
					If SB1->(DbSeek(xFilial("SB1") + cProduto))
						SW3->W3_ORG_ANU := SB1->B1_ORG_ANU
						SW3->W3_CRVORG2 := SB1->B1_CRVORG2
						SW3->W3_CRVORG3 := SB1->B1_CRVORG3
					EndIf
				EndIf

				MsUnlock()
			EndIf

		Case cParam == "ANTES_GRAVA_PO"
			// Antes de gravar o PO: percorre apenas os itens da SW3 referentes à capa atual (SW1)
			If Select("SW1") > 0 .And. Select("SW3") > 0 .And. ;
			   SW1->(FieldPos("W1_NUM")) > 0 .And. SW3->(FieldPos("W3_NUM")) > 0

				cNumPO := AllTrim(SW1->W1_NUM)

				If !Empty(cNumPO)
					ProcRegua(1)

					SW3->(DbSetOrder(1))

					// Posiciona no primeiro item da PO atual, assumindo índice por filial+W3_NUM+item
					If SW3->(DbSeek(xFilial("SW3") + cNumPO))

						// Ordenação de produtos em SB1 usada em todos os itens
						SB1->(DbSetOrder(1))

						While !SW3->(Eof()) .And. AllTrim(SW3->W3_NUM) == cNumPO
							RecLock("SW3", .F.)

							SW3->W3_CRVOBS := SW1->W1_CRVOBS
							SW3->W3_XOBSP  := SW1->W1_XOBSP

							cProduto := AllTrim(SW3->W3_COD_I)
							If !Empty(cProduto)
								If SB1->(DbSeek(xFilial("SB1") + cProduto))
									SW3->W3_ORG_ANU := SB1->B1_ORG_ANU
									SW3->W3_CRVORG2 := SB1->B1_CRVORG2
									SW3->W3_CRVORG3 := SB1->B1_CRVORG3
								EndIf
							EndIf

							MsUnlock()
							SW3->(DbSkip())
						EndDo
					EndIf
				EndIf
			EndIf

	End Case

Return

*---------------------------------*
// Apenas gatilha a informação na Work (fluxo SI) - NÃO grava na SW3 (evita lock)
// A rotina padrão copia a Work para a SW3 ao salvar.
*---------------------------------*
Static Function EICPO400FllW3()
	Local cProduto

	// Só preenche a Work (buffer) - sem RecLock, sem escrever na SW3
	If Select("Work") <= 0 .Or. Work->(Eof())
		Return
	EndIf

	// Código do item: no fluxo SI Referência a SW3 pode não estar no item atual; tenta Work e depois SW3
	cProduto := EICPO400GetCodItem()

	// Observações da capa (SW1) -> item na Work
	Work->W3_CRVOBS := SW1->W1_CRVOBS
	Work->W3_XOBSP  := SW1->W1_XOBSP

	// SB1 -> item na Work (ORG_ANU, CRVORG2, CRVORG3)
	If !Empty(cProduto)
		SB1->(DbSetOrder(1))
		If SB1->(DbSeek(xFilial("SB1") + cProduto))
			Work->W3_ORG_ANU := SB1->B1_ORG_ANU
			Work->W3_CRVORG2 := SB1->B1_CRVORG2
			Work->W3_CRVORG3 := SB1->B1_CRVORG3
		EndIf
	EndIf
Return

/*/{Protheus.doc} CVFluxoAnu
Guarda o fluxo original do item no campo customizado W3_XFLUXO e força o fluxo
padrão (WKFLUXO / W3_FLUXO) para "7" (Não Anuente) nos itens anuentes que ainda
não possuem LI. Com isso o item segue para a PLI automática e não fica pendente
na rotina de Confecção/Manutenção de LI (EICGI401).
Executada no ponto ANTES_GRV_POSICAO, antes de a Work ser gravada na SW3/SW5
(o padrão copia a Work para a SW3 via AvReplace, campo a campo pelo nome).
Itens que já possuem LI (WKQTDE_GI <> 0) não são alterados.
@type Static Function
@author Fernando Pessoa
@since 16/12/2026
@return Nil
/*/
Static Function CVFluxoAnu()
	Local aArea    := {}
	Local nOrdWork := 0
	Local nRecWork := 0
	Local nPosAnue := 0
	Local nPosQtGi := 0

	// Só atua se a Work existir e o campo customizado estiver criado na SW3 e na Work
	If Select("Work") <= 0 .Or. SW3->(FieldPos("W3_XFLUXO")) == 0
		Return Nil
	EndIf

	nPosAnue := Work->(FieldPos("W3_XFLUXO"))
	nPosQtGi := Work->(FieldPos("WKQTDE_GI"))

	If nPosAnue == 0
		Return Nil
	EndIf

	aArea    := GetArea()
	nOrdWork := Work->(IndexOrd())
	nRecWork := Work->(Recno())

	Work->(DbGoTop())
	While !Work->(Eof())

		If Work->WKFLAG
			If Work->WKFLUXO == "1"
				// Item anuente: só converte se ainda não possui LI
				If nPosQtGi == 0 .Or. Work->(FieldGet(nPosQtGi)) == 0
					Work->(FieldPut(nPosAnue, "1"))
					Work->WKFLUXO := "7"
				EndIf
			ElseIf Empty(Work->(FieldGet(nPosAnue)))
				// Registra o fluxo original também para os itens não anuentes
				Work->(FieldPut(nPosAnue, Work->WKFLUXO))
			EndIf
		EndIf

		Work->(DbSkip())
	EndDo

	Work->(DbSetOrder(nOrdWork))
	Work->(DbGoTo(nRecWork))
	RestArea(aArea)

Return Nil

*---------------------------------*
// Obtém código do item: Work, SW3 e SW1 (W1_COD_I no fluxo SI Referência / Copiar PO)
*---------------------------------*
Static Function EICPO400GetCodItem()
	Local cCod := ""
	Local aFld := {"W1_COD_I", "W3_COD_I", "W2_COD_I", "COD_I", "ITEM", "W2_ITEM", "CODPROD", "W3_ITEM"}
	Local nI, nPos

	// 1) Tenta na Work (vários nomes - evita "invalid field name")
	If Select("Work") > 0 .And. Work->(!Eof())
		For nI := 1 To Len(aFld)
			nPos := Work->(FieldPos(aFld[nI]))
			If nPos > 0
				cCod := AllTrim(Work->(FieldGet(nPos)))
				If !Empty(cCod)
					Exit
				EndIf
			EndIf
		Next nI
	EndIf
	// 2) SW3 (fluxo manual)
	If Empty(cCod) .And. Select("SW3") > 0 .And. SW3->(!Eof())
		cCod := AllTrim(SW3->W3_COD_I)
	EndIf
	// 3) SW1/W1 (fluxo SI Referência / Copiar PO - capa com código do item)
	If Empty(cCod) .And. Select("SW1") > 0 .And. SW1->(!Eof())
		If SW1->(FieldPos("W1_COD_I")) > 0
			cCod := AllTrim(SW1->W1_COD_I)
		EndIf
	EndIf
Return cCod 
