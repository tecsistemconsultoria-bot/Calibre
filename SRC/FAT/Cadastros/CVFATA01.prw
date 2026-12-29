#Include 'Protheus.ch'
#Include 'Parmtype.ch'
#Include 'FwMBrowse.ch'
#Include 'FwMVCDef.ch'

/***********************************************************************
Autor: Vinicius N. de Oliveira
Data: 27/12/2024
Consultoria: Proativa
Uso: Calibre
Tipo: Atualizações
Rotina: Faturamento
Função: CVFATA01
Info: Cadastro de Fretes
************************************************************************/
User Function CVFATA01()

	Local aAreaZZJ := ZZJ->(GetArea())
	Local aAreaZZK := ZZK->(GetArea())

	//Iniciamos a construção básica de um Browse.
	oBrowse := FWMBrowse():New()

	//Definimos a tabela que será exibida na Browse utilizando o método SetAlias
	oBrowse:SetAlias("ZZJ")

	//Definimos o título que será exibido como método SetDescription
	oBrowse:SetDescription("CADASTRO DE FRETES")

	//Legendas no Browse 
	oBrowse:AddLegend("ZZJ_ATIVO == '1'","GREEN" ,"Ativo"  ,"1")
	oBrowse:AddLegend("ZZJ_ATIVO == '2'","RED"   ,"Inativo","1")

	//Ativamos a classe
	oBrowse:Activate()

	RestArea(aAreaZZJ)
	RestArea(aAreaZZK)

Return

/*=================================================================
Autor: Vinicius N. de Oliveira
Data: 27/12/2024
Consultoria: Proativa 
Uso: Calibre
Info: Itens do menu (Browse)
*==================================================================*/
Static Function MenuDef()

	Local aRotina := {}

	//Opções do menu
	ADD OPTION aRotina TITLE "Pesquisar"  	           ACTION 'PesqBrw' 		 OPERATION 1  ACCESS 0
	ADD OPTION aRotina TITLE "Visualizar" 	           ACTION "VIEWDEF.CVFATA01" OPERATION 2  ACCESS 0
	ADD OPTION aRotina TITLE "Incluir"    	           ACTION "VIEWDEF.CVFATA01" OPERATION 3  ACCESS 0
	ADD OPTION aRotina TITLE "Alterar"    	           ACTION "VIEWDEF.CVFATA01" OPERATION 4  ACCESS 0
	ADD OPTION aRotina TITLE "Excluir"    	           ACTION "VIEWDEF.CVFATA01" OPERATION 5  ACCESS 0
	ADD OPTION aRotina TITLE "Imprimir" 	           ACTION "VIEWDEF.CVFATA01" OPERATION 8  ACCESS 0
	ADD OPTION aRotina TITLE "Legenda" 		           ACTION "U_xLegZZJ"  	     OPERATION 11 ACCESS 0
	ADD OPTION aRotina TITLE "Reajuste de Percentuais" ACTION "U_CVFATA03"  	 OPERATION 11 ACCESS 0
	ADD OPTION aRotina TITLE "Copiar Frete"            ACTION "U_xCpyZZJ"   	 OPERATION 11 ACCESS 0 //Fernando Pessoa - Tecsistem - 18/11/2026

Return(aRotina)

/*=================================================================
Autor: Vinicius N. de Oliveira
Data: 27/12/2024
Consultoria: Proativa 
Uso: Calibre
Info: Regras de visualização dos registros na tela
*==================================================================*/
Static Function ViewDef()

	Local oView
	Local oModel 	 := ModelDef()
	Local lViewUsado := .F.
	Local oStr1      := FWFormStruct(2,'ZZJ',/*bAvalCampo*/,lViewUsado)
	Local oStr2      := FWFormStruct(2,'ZZK',/*bAvalCampo*/,lViewUsado)

	//Cria o objeto de View
	oView := FWFormView():New()
	oView:Refresh()

	//Define qual o Modelo de dados será utilizado
	oView:SetModel(oModel)

	//Adiciona no nosso View um controle do tipo FormFields(antiga enchoice)
	oView:AddField('VIEW_ZZJ' , oStr1,'ZZJMASTER')
	oView:AddGrid('VIEW_ZZK'  , oStr2,'ZZKDETAIL')

	//Criar um "box" horizontal para receber algum elemento da view
	oView:CreateHorizontalBox('CABEC',40)
	oView:CreateHorizontalBox('GRID',60)

	//Relaciona o ID da View com o "box" para exibicao
	oView:SetOwnerView('VIEW_ZZJ','CABEC')
	oView:SetOwnerView('VIEW_ZZK','GRID')
	
	//Habilitando título
	oView:EnableTitleView('VIEW_ZZJ','Frete')
	oView:EnableTitleView('VIEW_ZZK','Valores')

	//Incluindo o preenchimento do campo item
	oView:AddIncrementField("VIEW_ZZK","ZZK_ITEM")

	//Removo os campos 
	oStr1:RemoveField('ZZJ_FILIAL')
	oStr2:RemoveField('ZZK_FILIAL')
	oStr2:RemoveField('ZZK_CODIGO')

	//Força o fechamento da janela na confirmação
	oView:SetCloseOnOk({||.T.})

Return(oView)

/*=================================================================
Autor: Vinicius N. de Oliveira
Data: 27/12/2024
Consultoria: Proativa 
Uso: Calibre
Info: Modelo do formulário
*==================================================================*/
Static Function ModelDef()

	Local oModel
	Local lViewUsado := .F.
	Local oStr1      := FWFormStruct(1,'ZZJ',/*bAvalCampo*/,lViewUsado) // Construção de uma estrutura de dados
	Local oStr2      := FWFormStruct(1,'ZZK',/*bAvalCampo*/,lViewUsado) // Construção de uma estrutura de dados

	//Cria o objeto do Modelo de Dados
	//Irie usar uma função CVFATA01V que será acionada quando eu clicar no botão "Confirmar"
	oModel := MPFormModel():New("CADASTRO DE FRETES", /*bPreValidacao*/, { | oModel | CVFATA01V(oModel)} , /*{ | oMdl | CVFATA01C( oMdl ) }*/ ,, /*bCancel*/ )

	// Adiciona ao modelo uma estrutura de formulário de edição por campo
	oModel:AddFields('ZZJMASTER',/*cOwner*/,oStr1,{|oModel|CVFATA01T(oModel)})

	oModel:AddGrid('ZZKDETAIL','ZZJMASTER',oStr2,/*bLinePre*/, /*bLinePost*/,/*bPre - Grid Inteiro*/,/*bPos - Grid Inteiro*/,/*bLoad - Carga do modelo manualmente*/)  //cOwner
	
	//IndexKey -> quero a ordenação e depois filtrado
	oModel:SetRelation("ZZKDETAIL", {{"ZZK_FILIAL", "FwXFilial('ZZJ')"}, {"ZZK_CODIGO", "ZZJ_CODIGO"}}, ZZK->(IndexKey(1)))

	oModel:SetDescription("CADASTRO DE FRETES")

	//Define a chave primaria utilizada pelo modelo
	oModel:SetPrimaryKey({"ZZK_FILIAL","ZZK_CODIGO"})

	//Setando as descrições
	oModel:GetModel('ZZJMASTER'):SetDescription('Modelo Cabecalho')
	oModel:GetModel('ZZKDETAIL'):SetDescription('Modelo Itens')

Return(oModel)

/*=================================================================
Autor: Vinicius N. de Oliveira
Data: 27/12/2024
Consultoria: Proativa 
Uso: Calibre
Info: Adiciono uma estrutura de formulário de edição por campo
*==================================================================*/
Static Function CVFATA01T(oModel)

	Local lRet  := .T.
	Local oStr2 := oModel:GetModel('ZZKDETAIL')

Return(lRet)

/*=================================================================
Autor: Vinicius N. de Oliveira
Data: 27/12/2024
Consultoria: Proativa 
Uso: Calibre
Info: Validações ao confirmar uma ação nOpc (Inclus.,Alter.,Exclu.)
*==================================================================*/
Static Function CVFATA01V(oModel)

	Local aArea   := GetArea()
	Local lRet    := .T.
	Local oStr1   := oModel:GetModel('ZZJMASTER')
	Local oStr2   := oModel:GetModel('ZZKDETAIL')
	Local nOpc    := oModel:GetOperation() //Tipo de operação - Inclusão = 3 / Alteração = 4 / Exclusão = 5
	Local nTotLin := oStr2:Length() //Total de linhas do grid 
	Local nX      := 0 //Contador

	If nOpc == 4 .Or. nOpc == 3 //Alteração ou Inclusão

		For nX := 1 To nTotLin

			//Função para ir para próxima linha que consta na variável nX
			oStr2:GoLine(nX)

			//Carrego as informações do cabeçalho na grid 
			oStr2:LoadValue('ZZK_FILIAL',oStr1:GetValue('ZZJ_FILIAL'))
			oStr2:LoadValue('ZZK_CODIGO',oStr1:GetValue('ZZJ_CODIGO'))
			// ---

		Next nX 

	Endif 

	//Restauro a área trabalhada
	RestArea(aArea)

	FwModelActive(oModel,.T.)

Return(lRet)

/*=================================================================
Autor: Vinicius N. de Oliveira
Data: 27/12/2024
Consultoria: Proativa 
Uso: Calibre
Info: Legendas do Cadastro
*==================================================================*/
User Function xLegZZJ()

	Local aLegenda := {}

	aAdd(aLegenda,{"BR_VERDE"    ,"Ativo"})
	aAdd(aLegenda,{"BR_VERMELHO" ,"Inativo"})

	BrwLegenda("Legendas","Legendas",aLegenda)

Return(Nil)

/*=================================================================
Autor: Vinicius N. de Oliveira
Data: 13/08/2025
Consultoria: Proativa 
Uso: Calibre
Info: Gatilho 
*==================================================================*/
User Function xGatZZJ1()

	Local oView      := FwViewActive()
	Local oZZJMaster := oView:GetModel():GetModel("ZZJMASTER")
	Local cTransp    := Posicione("SA4",1,xFilial("SA4")+oZZJMaster:GetValue('ZZJ_TRANSP'),'A4_NOME')

	//Atualizo o campo com o nome do vendedor
	oZZJMaster:LoadValue("ZZJ_NOME",cTransp)

Return(cTransp)

/*=================================================================
Autor: Vinicius N. de Oliveira
Data: 13/08/2025
Consultoria: Proativa 
Uso: Calibre
Info: Gatilho 
*==================================================================*/
User Function xGatZZJ2()

	Local oView      := FwViewActive()
	Local oZZJMaster := oView:GetModel():GetModel("ZZJMASTER")
	Local cMunicip   := Posicione("CC2",1,xFilial("CC2")+oZZJMaster:GetValue('ZZJ_UFORI')+oZZJMaster:GetValue('ZZJ_MUNORI'),'CC2_MUN')

	//Atualizo o campo com o nome do vendedor
	oZZJMaster:LoadValue("ZZJ_NMUNOR",cMunicip)

Return(cMunicip)

/*=================================================================
Autor: Vinicius N. de Oliveira
Data: 13/08/2025
Consultoria: Proativa 
Uso: Calibre
Info: Gatilho 
*==================================================================*/
User Function xGatZZJ3()

	Local oView      := FwViewActive()
	Local oZZJMaster := oView:GetModel():GetModel("ZZJMASTER")
	Local cMunicip   := Posicione("CC2",1,xFilial("CC2")+oZZJMaster:GetValue('ZZJ_UFDEST')+oZZJMaster:GetValue('ZZJ_MUNDES'),'CC2_MUN')

	//Atualizo o campo com o nome do vendedor
	oZZJMaster:LoadValue("ZZJ_NMUNDE",cMunicip)

Return(cMunicip)

/*/{Protheus.doc} xCpyZZJ
Cópia das tabelas de frete (ZZJ/ZZK) de uma transportadora origem para uma
transportadora destino, considerando apenas os estados de destino (ZZJ_UFDEST)
marcados pelo usuário. As rotas e faixas copiadas são gravadas INATIVAS e os
valores das faixas são informados em tela, sendo replicados para todas as faixas
de todas as rotas copiadas (campo não preenchido é gravado como zero).
A gravação ocorre em uma única transação, após a confirmação da tela de valores.
@type user function
@author Fernando Pessoa - Tecsistem
@since 18/11/2026
@version 1.0
@return Nil
/*/
User Function xCpyZZJ()

	Local aArea    := GetArea()
	Local aAreaZZJ := ZZJ->(GetArea())
	Local aAreaZZK := ZZK->(GetArea())
	Local aPar     := {"", "", ""}          //{Transp. Origem, Transp. Destino, Nome Transp. Destino}
	Local aRotas   := {}                    //{{aCabecalho, aFaixas}, ...}
	Local aCampos  := xCpoValZZK()          //Campos da ZZK informados na tela de valores
	Local aValores := {}
	Local aRes     := {0, 0, "", "", ""}    //{Qtd. rotas, Qtd. faixas, Cód. inicial, Cód. final, Mensagem de erro}
	Local cEOL     := Chr(13) + Chr(10)
	Local cMsg     := ""
	Local lOk      := .F.
	Local aUFs     := xListaUF()            //Estados de destino (marcações preservadas ao voltar da tela de valores)
	Local nAcao    := 0                     //Ação da tela de valores: 1 = Confirmar / 2 = Voltar / 3 = Cancelar
	Local lFim     := .F.
	Local lCopia   := .F.

	aValores := Array(Len(aCampos))
	aFill(aValores, 0)

	//O botão "Voltar" da tela de valores retorna à tela de parâmetros, mantendo as seleções e os valores já informados
	While !lFim
		If xTelaPar(ZZJ->ZZJ_TRANSP, aPar, aRotas, aUFs)
			nAcao := xTelaVal(aCampos, aValores)
			If nAcao <> 2
				lCopia := .T.
				lFim   := .T.
			EndIf
		Else
			lFim := .T.
		EndIf
	EndDo

	If lCopia

		Processa({|| lOk := xGrvCopia(aPar, aRotas, aCampos, aValores, aRes)}, "Cópia de Frete", "Copiando rotas...", .F.)

		If lOk
			cMsg := "Cópia concluída com sucesso." + cEOL + cEOL
			cMsg += "Transportadora destino: " + AllTrim(aPar[2]) + " - " + AllTrim(aPar[3]) + cEOL
			cMsg += "Rotas copiadas: " + cValToChar(aRes[1]) + cEOL
			cMsg += "Faixas copiadas: " + cValToChar(aRes[2]) + cEOL
			cMsg += "Códigos gerados: " + aRes[3] + " a " + aRes[4] + cEOL + cEOL
			cMsg += "As rotas foram gravadas como INATIVAS. Para ativá-las, utilize a opção Alterar."
			MsgInfo(cMsg, "Cópia de Frete")
		Else
			MsgStop("A cópia não foi concluída e nenhum registro foi gravado." + cEOL + cEOL + aRes[5], "Cópia de Frete")
		EndIf

	EndIf

	RestArea(aAreaZZK)
	RestArea(aAreaZZJ)
	RestArea(aArea)

Return(Nil)

/*/{Protheus.doc} xTelaPar
Tela de parâmetros da cópia: transportadora origem, transportadora destino e
seleção (markbrowse) dos estados de destino. Ao confirmar, executa as validações
e carrega as rotas da transportadora origem em aRotas.
@type static function
@author Fernando Pessoa - Tecsistem
@since 18/11/2026
@param cTraIni, character, Transportadora origem sugerida (registro posicionado no browse)
@param aPar, array, Retorno por referência: {Transp. Origem, Transp. Destino, Nome Transp. Destino}
@param aRotas, array, Retorno por referência: rotas da transportadora origem a copiar
@param aUFs, array, Estados de destino {{lMarcado, cUF, cNome}, ...} (marcações preservadas entre chamadas)
@return logical, .T. se o usuário confirmou e as validações passaram
@history 29/12/2026, Fernando Pessoa - Tecsistem, Reabertura pelo "Voltar" da tela de valores mantendo transportadoras e estados selecionados
/*/
Static Function xTelaPar(cTraIni, aPar, aRotas, aUFs)

	Local oDlg    := Nil
	Local oPnlUF  := Nil
	Local oBrwUF  := Nil
	Local oColuna := Nil
	Local oGetOri := Nil
	Local oGetDes := Nil
	Local oNomOri := Nil
	Local oNomDes := Nil
	Local oBtnOk  := Nil
	Local oBtnCan := Nil
	Local nTamTra := TamSX3("ZZJ_TRANSP")[1]
	Local lOk     := .F.

	//Variáveis Private exigidas pelo MSGET com consulta F3 (retorno via ReadVar)
	Private cCpyTrOri := PadR(cTraIni, nTamTra)
	Private cCpyTrDes := Space(nTamTra)
	Private cCpyNmOri := ""
	Private cCpyNmDes := ""

	//Retorno pelo "Voltar": mantém as transportadoras já confirmadas
	If !Empty(aPar[1])
		cCpyTrOri := PadR(aPar[1], nTamTra)
	EndIf
	If !Empty(aPar[2])
		cCpyTrDes := PadR(aPar[2], nTamTra)
	EndIf
	cCpyNmOri := xNomeTra(cCpyTrOri)
	cCpyNmDes := xNomeTra(cCpyTrDes)

	DEFINE MSDIALOG oDlg TITLE "Cópia de Frete" FROM 000, 000 TO 480, 560 PIXEL

	@ 008, 010 SAY "Transp. Origem" SIZE 060, 008 OF oDlg PIXEL
	@ 017, 010 MSGET oGetOri VAR cCpyTrOri SIZE 050, 010 OF oDlg PIXEL F3 "SA4" PICTURE "@!" VALID xVldTra(1, oNomOri)
	@ 017, 065 MSGET oNomOri VAR cCpyNmOri SIZE 205, 010 OF oDlg PIXEL WHEN .F.

	@ 033, 010 SAY "Transp. Destino" SIZE 060, 008 OF oDlg PIXEL
	@ 042, 010 MSGET oGetDes VAR cCpyTrDes SIZE 050, 010 OF oDlg PIXEL F3 "SA4" PICTURE "@!" VALID xVldTra(2, oNomDes)
	@ 042, 065 MSGET oNomDes VAR cCpyNmDes SIZE 205, 010 OF oDlg PIXEL WHEN .F.

	@ 058, 010 SAY "Estados de destino (clique no cabeçalho para marcar/desmarcar todos)" SIZE 260, 008 OF oDlg PIXEL

	oPnlUF := TPanel():New(067, 010, "", oDlg, , , , , , 260, 140)

	oBrwUF := FWBrowse():New()
	oBrwUF:SetDataArray()
	oBrwUF:SetArray(aUFs)
	oBrwUF:DisableConfig()
	oBrwUF:DisableReport()
	oBrwUF:SetOwner(oPnlUF)

	oBrwUF:AddMarkColumns({|| xImgMark(aUFs, oBrwUF:At())}, {|| xMarkUF(aUFs, oBrwUF)}, {|| xMarkTodos(aUFs, oBrwUF)})

	oColuna := FWBrwColumn():New()
	oColuna:SetData({|| aUFs[oBrwUF:At(), 2]})
	oColuna:SetTitle("UF")
	oColuna:SetType("C")
	oColuna:SetSize(02)
	oBrwUF:SetColumns({oColuna})

	oColuna := FWBrwColumn():New()
	oColuna:SetData({|| aUFs[oBrwUF:At(), 3]})
	oColuna:SetTitle("Estado")
	oColuna:SetType("C")
	oColuna:SetSize(25)
	oBrwUF:SetColumns({oColuna})

	oBrwUF:Activate()

	oBtnOk  := TButton():New(215, 160, "Confirmar", oDlg, {|| lOk := xConfPar(aUFs, aPar, aRotas, oDlg)}, 050, 015, , , .F., .T., .F., , .F., , , .F.)
	oBtnCan := TButton():New(215, 220, "Cancelar" , oDlg, {|| oDlg:End()}, 050, 015, , , .F., .T., .F., , .F., , , .F.)

	ACTIVATE MSDIALOG oDlg CENTERED

Return(lOk)

/*/{Protheus.doc} xVldTra
Valida a transportadora digitada (SA4) e atualiza o nome exibido em tela.
Campo vazio é aceito durante a digitação; a obrigatoriedade é validada na confirmação.
@type static function
@author Fernando Pessoa - Tecsistem
@since 18/11/2026
@param nTipo, numeric, 1 = Transportadora origem / 2 = Transportadora destino
@param oNome, object, Objeto TGet do nome da transportadora (para refresh)
@return logical, .T. se a transportadora é válida ou está vazia
/*/
Static Function xVldTra(nTipo, oNome)

	Local lRet  := .T.
	Local cCod  := ""
	Local cNome := ""

	If nTipo == 1
		cCod := cCpyTrOri
	Else
		cCod := cCpyTrDes
	EndIf

	If !Empty(cCod)
		lRet := ExistCpo("SA4", cCod, 1)
	EndIf

	If lRet
		cNome := xNomeTra(cCod)

		If nTipo == 1
			cCpyNmOri := cNome
		Else
			cCpyNmDes := cNome
		EndIf

		If oNome <> Nil
			oNome:Refresh()
		EndIf
	EndIf

Return(lRet)

/*/{Protheus.doc} xNomeTra
Retorna o nome da transportadora (A4_NOME) formatado para exibição em tela.
@type static function
@author Fernando Pessoa - Tecsistem
@since 18/11/2026
@param cCod, character, Código da transportadora
@return character, Nome da transportadora (vazio se não informada/não encontrada)
/*/
Static Function xNomeTra(cCod)

	Local cNome := ""

	If !Empty(cCod)
		cNome := AllTrim(Posicione("SA4", 1, xFilial("SA4") + cCod, "A4_NOME"))
	EndIf

Return(PadR(cNome, 60))

/*/{Protheus.doc} xConfPar
Valida os parâmetros da cópia ao confirmar a tela e carrega as rotas da
transportadora origem. Fecha a tela quando todas as validações passam.
@type static function
@author Fernando Pessoa - Tecsistem
@since 18/11/2026
@param aUFs, array, Lista de estados {lMarcado, cUF, cNome}
@param aPar, array, Retorno por referência dos parâmetros confirmados
@param aRotas, array, Retorno por referência das rotas a copiar
@param oDlg, object, Tela de parâmetros
@return logical, .T. se os parâmetros são válidos
/*/
Static Function xConfPar(aUFs, aPar, aRotas, oDlg)

	Local lRet   := .T.
	Local aSelUF := {}
	Local nX     := 0

	For nX := 1 To Len(aUFs)
		If aUFs[nX, 1]
			aAdd(aSelUF, aUFs[nX, 2])
		EndIf
	Next nX

	If Empty(cCpyTrOri) .Or. Empty(cCpyTrDes)
		MsgAlert("Informe a transportadora origem e a transportadora destino.", "Cópia de Frete")
		lRet := .F.
	ElseIf !ExistCpo("SA4", cCpyTrOri, 1) .Or. !ExistCpo("SA4", cCpyTrDes, 1)
		lRet := .F.
	ElseIf cCpyTrOri == cCpyTrDes
		MsgAlert("A transportadora destino deve ser diferente da transportadora origem.", "Cópia de Frete")
		lRet := .F.
	ElseIf Len(aSelUF) == 0
		MsgAlert("Selecione ao menos um estado de destino.", "Cópia de Frete")
		lRet := .F.
	ElseIf xTemTabela(cCpyTrDes)
		MsgAlert("ATENCAO: A transportadora " + AllTrim(cCpyTrDes) + " - " + AllTrim(cCpyNmDes) + " ja tem tabela de frete cadastrada.", "Cópia de Frete")
		lRet := .F.
	Else
		xCarRotas(cCpyTrOri, aSelUF, aRotas)

		If Len(aRotas) == 0
			MsgAlert("A transportadora origem não possui rotas de frete cadastradas para os estados selecionados.", "Cópia de Frete")
			lRet := .F.
		EndIf
	EndIf

	If lRet
		aPar[1] := cCpyTrOri
		aPar[2] := cCpyTrDes
		aPar[3] := AllTrim(cCpyNmDes)
		oDlg:End()
	EndIf

Return(lRet)

/*/{Protheus.doc} xTemTabela
Verifica se a transportadora já possui qualquer tabela de frete (ZZJ) na filial,
independente do estado.
@type static function
@author Fernando Pessoa - Tecsistem
@since 18/11/2026
@param cTransp, character, Código da transportadora
@return logical, .T. se já existe tabela de frete cadastrada
/*/
Static Function xTemTabela(cTransp)

	Local cQuery := ""
	Local oExec  := Nil
	Local nQtd   := 0

	cQuery := "SELECT COUNT(*) QTD"
	cQuery += "  FROM " + RetSqlName("ZZJ") + " ZZJ"
	cQuery += " WHERE ZZJ.D_E_L_E_T_ = ?"
	cQuery += "   AND ZZJ.ZZJ_FILIAL = ?"
	cQuery += "   AND ZZJ.ZZJ_TRANSP = ?"

	oExec := FWExecStatement():New(ChangeQuery(cQuery))
	oExec:SetString(1, " ")
	oExec:SetString(2, xFilial("ZZJ"))
	oExec:SetString(3, cTransp)

	nQtd := oExec:ExecScalar("QTD")

	oExec:Destroy()

Return(nQtd > 0)

/*/{Protheus.doc} xCarRotas
Carrega as rotas (ZZJ) da transportadora origem nos estados de destino
selecionados, com suas faixas (ZZK).
Estrutura de cada rota: {aCabecalho, aFaixas}
- aCabecalho: {ZZJ_CODIGO, ZZJ_UFORI, ZZJ_MUNORI, ZZJ_NMUNOR, ZZJ_UFDEST,
               ZZJ_MUNDES, ZZJ_NMUNDE, ZZJ_CEPINI, ZZJ_CEPFIM}
- aFaixas   : {{ZZK_ITEM, ZZK_MODAL, ZZK_FRPESO, ZZK_FXMIN, ZZK_FXMAX}, ...}
@type static function
@author Fernando Pessoa - Tecsistem
@since 18/11/2026
@param cTransp, character, Transportadora origem
@param aSelUF, array, Estados de destino selecionados
@param aRotas, array, Retorno por referência das rotas
@return Nil
/*/
Static Function xCarRotas(cTransp, aSelUF, aRotas)

	Local cQuery  := ""
	Local oExec   := Nil
	Local cAlias  := ""
	Local cCodAnt := ""
	Local nRota   := 0

	aSize(aRotas, 0)

	cQuery := "SELECT ZZJ.ZZJ_CODIGO, ZZJ.ZZJ_UFORI, ZZJ.ZZJ_MUNORI, ZZJ.ZZJ_NMUNOR,"
	cQuery += "       ZZJ.ZZJ_UFDEST, ZZJ.ZZJ_MUNDES, ZZJ.ZZJ_NMUNDE, ZZJ.ZZJ_CEPINI, ZZJ.ZZJ_CEPFIM,"
	cQuery += "       ZZK.ZZK_ITEM, ZZK.ZZK_MODAL, ZZK.ZZK_FRPESO, ZZK.ZZK_FXMIN, ZZK.ZZK_FXMAX"
	cQuery += "  FROM " + RetSqlName("ZZJ") + " ZZJ"
	cQuery += "  LEFT JOIN " + RetSqlName("ZZK") + " ZZK"
	cQuery += "    ON ZZK.ZZK_FILIAL = ZZJ.ZZJ_FILIAL"
	cQuery += "   AND ZZK.ZZK_CODIGO = ZZJ.ZZJ_CODIGO"
	cQuery += "   AND ZZK.D_E_L_E_T_ = ?"
	cQuery += " WHERE ZZJ.D_E_L_E_T_ = ?"
	cQuery += "   AND ZZJ.ZZJ_FILIAL = ?"
	cQuery += "   AND ZZJ.ZZJ_TRANSP = ?"
	cQuery += "   AND ZZJ.ZZJ_UFDEST IN (?)"
	cQuery += " ORDER BY ZZJ.ZZJ_CODIGO, ZZK.ZZK_ITEM"

	oExec := FWExecStatement():New(ChangeQuery(cQuery))
	oExec:SetString(1, " ")
	oExec:SetString(2, " ")
	oExec:SetString(3, xFilial("ZZJ"))
	oExec:SetString(4, cTransp)
	oExec:SetIn(5, aSelUF)

	cAlias := oExec:OpenAlias(GetNextAlias())

	TCSetField(cAlias, "ZZK_FRPESO", "N", TamSX3("ZZK_FRPESO")[1], TamSX3("ZZK_FRPESO")[2])
	TCSetField(cAlias, "ZZK_FXMIN" , "N", TamSX3("ZZK_FXMIN")[1] , TamSX3("ZZK_FXMIN")[2])
	TCSetField(cAlias, "ZZK_FXMAX" , "N", TamSX3("ZZK_FXMAX")[1] , TamSX3("ZZK_FXMAX")[2])

	While !(cAlias)->(Eof())

		If (cAlias)->ZZJ_CODIGO <> cCodAnt
			cCodAnt := (cAlias)->ZZJ_CODIGO
			aAdd(aRotas, {{(cAlias)->ZZJ_CODIGO, (cAlias)->ZZJ_UFORI , (cAlias)->ZZJ_MUNORI, (cAlias)->ZZJ_NMUNOR,;
			               (cAlias)->ZZJ_UFDEST, (cAlias)->ZZJ_MUNDES, (cAlias)->ZZJ_NMUNDE,;
			               (cAlias)->ZZJ_CEPINI, (cAlias)->ZZJ_CEPFIM}, {}})
			nRota := Len(aRotas)
		EndIf

		//Rota sem faixas (LEFT JOIN sem correspondência) não gera item
		If !Empty((cAlias)->ZZK_ITEM)
			aAdd(aRotas[nRota, 2], {(cAlias)->ZZK_ITEM, (cAlias)->ZZK_MODAL, (cAlias)->ZZK_FRPESO, (cAlias)->ZZK_FXMIN, (cAlias)->ZZK_FXMAX})
		EndIf

		(cAlias)->(DbSkip())
	EndDo

	(cAlias)->(DbCloseArea())
	oExec:Destroy()

Return(Nil)

/*/{Protheus.doc} xTelaVal
Tela de preenchimento dos valores das faixas. Os campos iniciam zerados.
Ao cancelar/fechar, solicita confirmação e, se confirmado, retorna todos os
valores zerados. O botão "Voltar" fecha a tela sem gravar e retorna à tela de
parâmetros, mantendo os valores já digitados.
@type static function
@author Fernando Pessoa - Tecsistem
@since 18/11/2026
@param aCampos, array, Campos da ZZK exibidos na tela
@param aVal, array, Valores das faixas, na mesma ordem de aCampos (atualizado por referência)
@return numeric, Ação executada: 1 = Confirmar / 2 = Voltar / 3 = Cancelar (valores zerados)
@history 29/12/2026, Fernando Pessoa - Tecsistem, Inclusão do botão "Voltar" e da confirmação da cópia
/*/
Static Function xTelaVal(aCampos, aVal)

	Local oDlg    := Nil
	Local oBtnOk  := Nil
	Local oBtnCan := Nil
	Local oBtnVol := Nil
	Local aGets   := {}
	Local nX      := 0
	Local nLin    := 0
	Local nCol    := 0
	Local aCtl    := {0}    //{nAcao} 0 = Nenhuma / 1 = Confirmar / 2 = Voltar / 3 = Cancelar - em array para ser atualizado antes do fechamento

	DEFINE MSDIALOG oDlg TITLE "Cópia de Frete - Valores das faixas" FROM 000, 000 TO 450, 650 PIXEL

	@ 005, 010 SAY "Os valores informados serão gravados em todas as faixas de todas as rotas copiadas. Campos não preenchidos serão gravados como zero." SIZE 305, 016 OF oDlg PIXEL

	For nX := 1 To Len(aCampos)
		nLin := 025 + (Int((nX - 1) / 3) * 026)
		nCol := 010 + (Mod(nX - 1, 3) * 105)
		aAdd(aGets, xCriaGet(oDlg, nLin, nCol, aVal, nX, aCampos[nX]))
	Next nX

	oBtnVol := TButton():New(195, 140, "Voltar"   , oDlg, {|| xVoltVal(oDlg, aCtl)}, 050, 015, , , .F., .T., .F., , .F., , , .F.)
	oBtnOk  := TButton():New(195, 200, "Confirmar", oDlg, {|| xConfVal(aVal, aCampos, oDlg, aCtl)}, 050, 015, , , .F., .T., .F., , .F., , , .F.)
	oBtnCan := TButton():New(195, 260, "Cancelar" , oDlg, {|| oDlg:End()}, 050, 015, , , .F., .T., .F., , .F., , , .F.)

	//O VALID trata Cancelar, ESC e o fechamento pelo "X" da janela
	ACTIVATE MSDIALOG oDlg CENTERED VALID (aCtl[1] <> 0 .Or. xCancVal(aVal))

	//Fechada sem Confirmar/Voltar: cancelamento aceito em xCancVal (valores zerados)
	If aCtl[1] == 0
		aCtl[1] := 3
	EndIf

Return(aCtl[1])

/*/{Protheus.doc} xCriaGet
Cria um TGet numérico vinculado a uma posição do array de valores, com título e
máscara do dicionário (SX3). Função separada para que cada bloco de código
mantenha sua própria posição (nPos).
@type static function
@author Fernando Pessoa - Tecsistem
@since 18/11/2026
@param oDlg, object, Tela de valores
@param nLin, numeric, Linha
@param nCol, numeric, Coluna
@param aVal, array, Array de valores
@param nPos, numeric, Posição no array de valores
@param cCampo, character, Campo da ZZK
@return object, Objeto TGet criado
/*/
Static Function xCriaGet(oDlg, nLin, nCol, aVal, nPos, cCampo)

	Local oGet    := Nil
	Local bSetGet := {|xValor| xGetSet(aVal, nPos, xValor)}
	Local bValid  := {|| xVldPos(aVal, nPos, cCampo)}

	//Parâmetro 28 (lHasButton) = .F.: não exibe o botão padrão (calculadora) ao lado do campo
	oGet := TGet():New(nLin, nCol, bSetGet, oDlg, 095, 010, PesqPict("ZZK", cCampo), bValid, 0, , , .F., , .T., , .F., , .F., .F., , .F., .F., , , , , , .F., , , AllTrim(RetTitle(cCampo)), 1)
	oGet:lHasButton := .F.

Return(oGet)

/*/{Protheus.doc} xGetSet
Bloco get/set genérico para TGet vinculado a posição de array.
@type static function
@author Fernando Pessoa - Tecsistem
@since 18/11/2026
@param aArr, array, Array de valores
@param nPos, numeric, Posição no array
@param xValor, variant, Valor a atribuir (Nil = somente leitura)
@return variant, Valor atual da posição
/*/
Static Function xGetSet(aArr, nPos, xValor)

	If ValType(xValor) <> "U"
		aArr[nPos] := xValor
	EndIf

Return(aArr[nPos])

/*/{Protheus.doc} xVldPos
Valida que o valor informado não é negativo.
@type static function
@author Fernando Pessoa - Tecsistem
@since 18/11/2026
@param aVal, array, Array de valores
@param nPos, numeric, Posição no array
@param cCampo, character, Campo da ZZK
@return logical, .T. se o valor é maior ou igual a zero
/*/
Static Function xVldPos(aVal, nPos, cCampo)

	Local lRet := .T.

	If aVal[nPos] < 0
		MsgAlert("O campo " + AllTrim(RetTitle(cCampo)) + " não pode ser negativo.", "Cópia de Frete")
		lRet := .F.
	EndIf

Return(lRet)

/*/{Protheus.doc} xConfVal
Confirmação da tela de valores: valida todos os campos, solicita a confirmação
da cópia ao usuário, marca a confirmação e fecha a tela. A marcação (aCtl[1])
deve ocorrer ANTES do oDlg:End(), pois o End() dispara o VALID da tela, que trata
como cancelamento quando não confirmado. Se o usuário não confirmar a cópia, a
tela permanece aberta com os valores digitados.
@type static function
@author Fernando Pessoa - Tecsistem
@since 18/11/2026
@param aVal, array, Array de valores
@param aCampos, array, Campos da ZZK
@param oDlg, object, Tela de valores
@param aCtl, array, Controle da tela {nAcao} (atualizado por referência)
@return logical, .T. se os valores são válidos e a cópia foi confirmada
@history 29/12/2026, Fernando Pessoa - Tecsistem, Inclusão da pergunta de confirmação da cópia
/*/
Static Function xConfVal(aVal, aCampos, oDlg, aCtl)

	Local lRet := .T.
	Local nX   := 0

	For nX := 1 To Len(aCampos)
		If !xVldPos(aVal, nX, aCampos[nX])
			lRet := .F.
			Exit
		EndIf
	Next nX

	If lRet
		If MsgYesNo("ATENCAO: Deseja realmente seguir com esta copia?", "Cópia de Frete")
			aCtl[1] := 1
			oDlg:End()
		Else
			lRet := .F.
		EndIf
	EndIf

Return(lRet)

/*/{Protheus.doc} xVoltVal
Ação do botão "Voltar" da tela de valores: fecha a tela sem gravar e sem
zerar os valores, retornando à tela de parâmetros da cópia. A marcação
(aCtl[1]) deve ocorrer ANTES do oDlg:End(), para não disparar o cancelamento.
@type static function
@author Fernando Pessoa - Tecsistem
@since 29/12/2026
@param oDlg, object, Tela de valores
@param aCtl, array, Controle da tela {nAcao} (atualizado por referência)
@return Nil
/*/
Static Function xVoltVal(oDlg, aCtl)

	aCtl[1] := 2
	oDlg:End()

Return(Nil)

/*/{Protheus.doc} xCancVal
Cancelamento da tela de valores. Confirma com o usuário e, se aceito, zera
todos os valores.
@type static function
@author Fernando Pessoa - Tecsistem
@since 18/11/2026
@param aVal, array, Array de valores
@return logical, .T. permite fechar a tela / .F. mantém a tela aberta
/*/
Static Function xCancVal(aVal)

	Local lRet := .F.

	If MsgYesNo("ATENCAO: ao cancelar, todos os valores serão gravados como zero. Deseja continuar?", "Cópia de Frete")
		aFill(aVal, 0)
		lRet := .T.
	EndIf

Return(lRet)

/*/{Protheus.doc} xGrvCopia
Grava a cópia das rotas (ZZJ) e faixas (ZZK) para a transportadora destino em
uma única transação. Em caso de erro, desfaz toda a cópia.
@type static function
@author Fernando Pessoa - Tecsistem
@since 18/11/2026
@param aPar, array, {Transp. Origem, Transp. Destino, Nome Transp. Destino}
@param aRotas, array, Rotas a copiar (ver xCarRotas)
@param aCampos, array, Campos da ZZK informados em tela
@param aVal, array, Valores informados em tela
@param aRes, array, Retorno por referência: {Qtd. rotas, Qtd. faixas, Cód. inicial, Cód. final, Mensagem de erro}
@return logical, .T. se a cópia foi gravada
/*/
Static Function xGrvCopia(aPar, aRotas, aCampos, aVal, aRes)

	Local lRet     := .T.
	Local bErroAnt := Nil
	Local aErro    := {""}
	Local aPosCpo  := {}
	Local aCab     := {}
	Local aFaixas  := {}
	Local cFilZZJ  := xFilial("ZZJ")
	Local cFilZZK  := xFilial("ZZK")
	Local cNovoCod := ""
	Local cMaxCod  := ""
	Local lSX8Pend := .F.
	Local nR       := 0
	Local nI       := 0
	Local nC       := 0

	ProcRegua(Len(aRotas))

	//Posição física dos campos de valor na ZZK (calculada uma única vez)
	For nC := 1 To Len(aCampos)
		aAdd(aPosCpo, ZZK->(FieldPos(aCampos[nC])))
	Next nC

	//Revalida: a tabela pode ter sido incluída por outro usuário enquanto as telas estavam abertas
	If xTemTabela(aPar[2])
		aRes[5] := "ATENCAO: A transportadora " + AllTrim(aPar[2]) + " - " + aPar[3] + " ja tem tabela de frete cadastrada."
		lRet    := .F.
	EndIf

	If lRet

		//Maior código já utilizado na ZZJ, inclusive de registros excluídos, para nunca reaproveitar códigos
		cMaxCod := xMaxCodZZJ()

		bErroAnt := ErrorBlock({|oErro| xErroCpy(oErro, aErro)})

		Begin Transaction

			Begin Sequence

				ZZJ->(DbSetOrder(1)) //ZZJ_FILIAL+ZZJ_CODIGO

				For nR := 1 To Len(aRotas)

					aCab    := aRotas[nR, 1]
					aFaixas := aRotas[nR, 2]

					IncProc("Copiando rota " + cValToChar(nR) + " de " + cValToChar(Len(aRotas)))

					//Próximo código sequencial (mesmo inicializador do dicionário). Avança o SXE enquanto o
					//código for menor/igual ao maior já utilizado (inclusive excluídos) ou já existir na ZZJ
					cNovoCod := GetSXENum("ZZJ", "ZZJ_CODIGO")
					lSX8Pend := .T.

					While cNovoCod <= cMaxCod .Or. ZZJ->(DbSeek(cFilZZJ + cNovoCod))
						ConfirmSX8()
						cNovoCod := GetSXENum("ZZJ", "ZZJ_CODIGO")
					EndDo

					RecLock("ZZJ", .T.)
					ZZJ->ZZJ_FILIAL := cFilZZJ
					ZZJ->ZZJ_CODIGO := cNovoCod
					ZZJ->ZZJ_TRANSP := aPar[2]
					ZZJ->ZZJ_NOME   := aPar[3]
					ZZJ->ZZJ_UFORI  := aCab[2]
					ZZJ->ZZJ_MUNORI := aCab[3]
					ZZJ->ZZJ_NMUNOR := aCab[4]
					ZZJ->ZZJ_UFDEST := aCab[5]
					ZZJ->ZZJ_MUNDES := aCab[6]
					ZZJ->ZZJ_NMUNDE := aCab[7]
					ZZJ->ZZJ_CEPINI := aCab[8]
					ZZJ->ZZJ_CEPFIM := aCab[9]
					ZZJ->ZZJ_ATIVO  := "2"
					ZZJ->(MsUnlock())

					ConfirmSX8()
					lSX8Pend := .F.

					For nI := 1 To Len(aFaixas)

						RecLock("ZZK", .T.)
						ZZK->ZZK_FILIAL := cFilZZK
						ZZK->ZZK_CODIGO := cNovoCod
						ZZK->ZZK_ITEM   := aFaixas[nI, 1]
						ZZK->ZZK_MODAL  := aFaixas[nI, 2]
						ZZK->ZZK_FRPESO := aFaixas[nI, 3]
						ZZK->ZZK_FXMIN  := aFaixas[nI, 4]
						ZZK->ZZK_FXMAX  := aFaixas[nI, 5]
						ZZK->ZZK_ATIVO  := "2"

						For nC := 1 To Len(aPosCpo)
							ZZK->(FieldPut(aPosCpo[nC], aVal[nC]))
						Next nC

						ZZK->(MsUnlock())

						aRes[2]++
					Next nI

					aRes[1]++

					If Empty(aRes[3])
						aRes[3] := cNovoCod
					EndIf
					aRes[4] := cNovoCod

				Next nR

			Recover

				lRet := .F.

				If lSX8Pend
					RollBackSX8()
				EndIf

				DisarmTransaction()

			End Sequence

		End Transaction

		ErrorBlock(bErroAnt)

		If lRet
			FWLogMsg("INFO", , "CVFATA01", "xCpyZZJ", , "01", "Copia de frete " + AllTrim(aPar[1]) + " -> " + AllTrim(aPar[2]) + ": " + cValToChar(aRes[1]) + " rotas, " + cValToChar(aRes[2]) + " faixas (" + aRes[3] + " a " + aRes[4] + ") - usuario " + RetCodUsr(), 0, 0, {})
		Else
			aRes[1] := 0
			aRes[2] := 0
			aRes[5] := "Erro: " + aErro[1]
			FWLogMsg("ERROR", , "CVFATA01", "xCpyZZJ", , "02", "Falha na copia de frete " + AllTrim(aPar[1]) + " -> " + AllTrim(aPar[2]) + ": " + aErro[1], 0, 0, {})
		EndIf

	EndIf

Return(lRet)

/*/{Protheus.doc} xMaxCodZZJ
Retorna o maior ZZJ_CODIGO já utilizado na filial, INCLUINDO registros excluídos
(sem filtro de D_E_L_E_T_ propositalmente). Evita que a cópia reaproveite o código
de uma rota excluída, que pode estar referenciado em pedidos/notas (F2_ZINFFRE).
@type static function
@author Fernando Pessoa - Tecsistem
@since 18/11/2026
@return character, Maior código utilizado (vazio se não houver registros)
/*/
Static Function xMaxCodZZJ()

	Local cQuery  := ""
	Local oExec   := Nil
	Local xMaxCod := Nil
	Local cMaxCod := ""

	cQuery := "SELECT MAX(ZZJ.ZZJ_CODIGO) MAXCOD"
	cQuery += "  FROM " + RetSqlName("ZZJ") + " ZZJ"
	cQuery += " WHERE ZZJ.ZZJ_FILIAL = ?"

	oExec := FWExecStatement():New(ChangeQuery(cQuery))
	oExec:SetString(1, xFilial("ZZJ"))

	xMaxCod := oExec:ExecScalar("MAXCOD")

	oExec:Destroy()

	If ValType(xMaxCod) == "C"
		cMaxCod := xMaxCod
	EndIf

Return(cMaxCod)

/*/{Protheus.doc} xErroCpy
Tratamento de erro da gravação da cópia: guarda a descrição e interrompe a
sequência para que a transação seja desfeita.
@type static function
@author Fernando Pessoa - Tecsistem
@since 18/11/2026
@param oErro, object, Objeto de erro
@param aErro, array, Retorno por referência da descrição do erro
@return Nil
/*/
Static Function xErroCpy(oErro, aErro)

	aErro[1] := AllTrim(oErro:Description)

	Break(oErro)

Return(Nil)

/*/{Protheus.doc} xCpoValZZK
Campos da ZZK informados na tela de valores da cópia (definidos pelo cliente).
@type static function
@author Fernando Pessoa - Tecsistem
@since 18/11/2026
@return array, Lista de campos
/*/
Static Function xCpoValZZK()

	Local aCampos := {}

	aCampos := {"ZZK_ADQUIM", "ZZK_ADVALO", "ZZK_GRISVL", "ZZK_GRIS"  , "ZZK_PESOEX", "ZZK_TXCOLE",;
	            "ZZK_TXENTR", "ZZK_COLEXC", "ZZK_DESPAC", "ZZK_DESPEX", "ZZK_NOTADE", "ZZK_TXTDA" ,;
	            "ZZK_TXTDE" , "ZZK_PEDAGI", "ZZK_TXADM" , "ZZK_TRT"   , "ZZK_OUTROS", "ZZK_LEAD"}

Return(aCampos)

/*/{Protheus.doc} xListaUF
Lista dos estados para seleção na cópia de frete.
@type static function
@author Fernando Pessoa - Tecsistem
@since 18/11/2026
@return array, {{lMarcado, cUF, cNome}, ...}
/*/
Static Function xListaUF()

	Local aUFs := {}

	aAdd(aUFs, {.F., "AC", "Acre"})
	aAdd(aUFs, {.F., "AL", "Alagoas"})
	aAdd(aUFs, {.F., "AM", "Amazonas"})
	aAdd(aUFs, {.F., "AP", "Amapá"})
	aAdd(aUFs, {.F., "BA", "Bahia"})
	aAdd(aUFs, {.F., "CE", "Ceará"})
	aAdd(aUFs, {.F., "DF", "Distrito Federal"})
	aAdd(aUFs, {.F., "ES", "Espírito Santo"})
	aAdd(aUFs, {.F., "GO", "Goiás"})
	aAdd(aUFs, {.F., "MA", "Maranhão"})
	aAdd(aUFs, {.F., "MG", "Minas Gerais"})
	aAdd(aUFs, {.F., "MS", "Mato Grosso do Sul"})
	aAdd(aUFs, {.F., "MT", "Mato Grosso"})
	aAdd(aUFs, {.F., "PA", "Pará"})
	aAdd(aUFs, {.F., "PB", "Paraíba"})
	aAdd(aUFs, {.F., "PE", "Pernambuco"})
	aAdd(aUFs, {.F., "PI", "Piauí"})
	aAdd(aUFs, {.F., "PR", "Paraná"})
	aAdd(aUFs, {.F., "RJ", "Rio de Janeiro"})
	aAdd(aUFs, {.F., "RN", "Rio Grande do Norte"})
	aAdd(aUFs, {.F., "RO", "Rondônia"})
	aAdd(aUFs, {.F., "RR", "Roraima"})
	aAdd(aUFs, {.F., "RS", "Rio Grande do Sul"})
	aAdd(aUFs, {.F., "SC", "Santa Catarina"})
	aAdd(aUFs, {.F., "SE", "Sergipe"})
	aAdd(aUFs, {.F., "SP", "São Paulo"})
	aAdd(aUFs, {.F., "TO", "Tocantins"})

Return(aUFs)

/*/{Protheus.doc} xImgMark
Imagem da coluna de marcação do browse de estados.
@type static function
@author Fernando Pessoa - Tecsistem
@since 18/11/2026
@param aUFs, array, Lista de estados
@param nLin, numeric, Linha atual do browse
@return character, Nome do recurso de imagem
/*/
Static Function xImgMark(aUFs, nLin)

	Local cImg := "LBNO"

	If nLin > 0 .And. nLin <= Len(aUFs) .And. aUFs[nLin, 1]
		cImg := "LBOK"
	EndIf

Return(cImg)

/*/{Protheus.doc} xMarkUF
Marca/desmarca o estado da linha atual.
@type static function
@author Fernando Pessoa - Tecsistem
@since 18/11/2026
@param aUFs, array, Lista de estados
@param oBrw, object, Browse de estados
@return logical, .T.
/*/
Static Function xMarkUF(aUFs, oBrw)

	Local nLin := oBrw:At()

	aUFs[nLin, 1] := !aUFs[nLin, 1]

	oBrw:Refresh()

Return(.T.)

/*/{Protheus.doc} xMarkTodos
Marca todos os estados; se todos já estiverem marcados, desmarca todos.
@type static function
@author Fernando Pessoa - Tecsistem
@since 18/11/2026
@param aUFs, array, Lista de estados
@param oBrw, object, Browse de estados
@return logical, .T.
/*/
Static Function xMarkTodos(aUFs, oBrw)

	Local lMarca := .F.
	Local nX     := 0

	For nX := 1 To Len(aUFs)
		If !aUFs[nX, 1]
			lMarca := .T.
			Exit
		EndIf
	Next nX

	For nX := 1 To Len(aUFs)
		aUFs[nX, 1] := lMarca
	Next nX

	oBrw:Refresh()

Return(.T.)
