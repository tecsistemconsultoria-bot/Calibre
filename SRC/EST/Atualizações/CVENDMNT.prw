#Include "PROTHEUS.CH"
#Include "TOPCONN.CH"
#Include "FWMVCDEF.CH"

Static oBmpConfOK := LoadBitmap(GetResource(), "LBOK")
Static oBmpConfNo := LoadBitmap(GetResource(), "LBNO")

/*=================================================================
Autor: Nicolas B. Fernandes
Data: 04/08/2026
Uso: Calibre
Funcao: CVENDMNT
Info: Conferencia de Recebimento de Importacao - filtra itens da SDA
      pelo processo (DA_XHAWB / D1_CONHEC). DA_XHAWB e campo real.
      Grid editavel com gravacao direta. Ao concluir todos os itens,
      oferece enviar e-mail com planilha anexa 
      pros destinatarios cadastrados na SX5 (X5_TABELA = "XL").
*==================================================================*/
User Function CVENDMNT()
    Local aParam := {}

    If !CVRecFiltro(@aParam)
        Return
    EndIf

    CVRecTela(aParam)
Return

/*=================================================================
Funcao: CVRecFiltro
Info: Filtro somente pelo processo (D1_CONHEC).
      Filtrar abre para conferencia; Visualizar abre so leitura.
Fernando Pessoa - TecSistem - 21/10/2026
*==================================================================*/
Static Function CVRecFiltro(aParam)
    Local lRet       := .F.
    Local lVisual    := .F.
    Local oDlg
    Local cProcesso  := Space(TamSX3("D1_CONHEC")[1])
    Local oGetProc, oBtn1, oBtn2, oBtn3

    DEFINE MSDIALOG oDlg TITLE "Filtro - Conferencia de Recebimento" FROM 0,0 TO 160,420 PIXEL

    @ 018,010 SAY "Processo:" SIZE 050,008 OF oDlg PIXEL
    @ 016,060 MSGET oGetProc VAR cProcesso SIZE 130,010 OF oDlg PIXEL PICTURE "@!"

    @ 045,030 BUTTON oBtn1 PROMPT "Filtrar"    SIZE 050,014 OF oDlg PIXEL ACTION (lRet := .T., lVisual := .F., oDlg:End())
    @ 045,085 BUTTON oBtn3 PROMPT "Visualizar" SIZE 050,014 OF oDlg PIXEL ACTION (lRet := .T., lVisual := .T., oDlg:End())
    @ 045,140 BUTTON oBtn2 PROMPT "Cancelar"   SIZE 050,014 OF oDlg PIXEL ACTION (lRet := .F., oDlg:End())

    ACTIVATE MSDIALOG oDlg CENTERED

    If lRet
        If !Empty(AllTrim(cProcesso))
            aParam := {"PROC", AllTrim(cProcesso), "", lVisual}
        Else
            MsgAlert("Informe o numero do processo.", "Atencao")
            Return CVRecFiltro(@aParam)
        EndIf
    EndIf
Return lRet

/*=================================================================
Funcao: CVRecCampos
Info: Campos da grid, ordem/titulos do documento de especificacao
      (nao do X3_TITULO do SX3). 3o elemento = editavel (aAlter).
*==================================================================*/
Static Function CVRecCampos()
Return {;
    {"Nota Fiscal",    "DA_DOC",      .F.},;
    {"Item NF",        "D1_ITEM",     .F.},;
    {"PV Pend.?",      "DA_XPV",      .F.},;
    {"Produto",        "DA_PRODUTO",  .F.},;
    {"Descricao",      "DA_ZDESC",    .F.},;
    {"UM",             "DA_XUM",      .F.},;
    {"Qtd Original",   "DA_QTDORI",   .F.},;
    {"Qtd. Receb.",    "DA_XQTDREC",  .T.},;
    {"Conferido",      "DA_XCONF",    .T.},;
    {"Armazem",        "DA_LOCAL",    .F.},;
    {"Lote",           "DA_LOTECTL",  .F.},;
    {"Dat Validade",   "DA_CRDTVLL",  .F.},;
    {"Obs. Import.",   "DA_XOBS",     .T.},;
    {"Cod. Compra",    "DA_XCOD",     .F.},;
    {"Qtd Emb Com",    "DA_XQE",      .F.},;
    {"Cod. Venda",     "DA_XCODV",    .F.},;
    {"Qtd Emb Ven",    "DA_XQEV",     .F.},;
    {"Control Cert",   "DA_XCTRCER",  .F.},;
    {"Tem Certif.?",   "DA_XCERT",    .F.},;
    {"Perigoso?",      "DA_CRVDG",    .F.},;
    {"Contr. Temp.",   "DA_XCONTMP",  .F.},;
    {"Temp. Transp",   "DA_XTMPTRA",  .F.},;
    {"Temp. Armaz.",   "DA_XTMPARM",  .F.},;
    {"Orgao Anuent",   "DA_XORGANU",  .F.},;
    {"Usuario Conf.",  "DA_XUSRCF",   .F.}}

/*=================================================================
Funcao: CVRecSX3Dic
Info: {campo,picture,f3} de cada campo da SDA no SX3.
*==================================================================*/
Static Function CVRecSX3Dic()
    Local aDic     := {}
    Local aAreaSX3 := SX3->(GetArea())

    SX3->(DbSetOrder(1))
    If SX3->(DbSeek("SDA"))
        While SX3->(!Eof()) .And. SX3->X3_ARQUIVO == "SDA"
            aAdd(aDic, { AllTrim(SX3->X3_CAMPO),;
                         AllTrim(SX3->X3_PICTURE),;
                         AllTrim(SX3->X3_F3) })
            SX3->(DbSkip())
        EndDo
    EndIf

    RestArea(aAreaSX3)
Return aDic

/*=================================================================
Funcao: CVRecEstrutura
Info: SDA->(DbStruct()) - {Nome,Tipo,Tamanho,Decimal} por campo.
*==================================================================*/
Static Function CVRecEstrutura()
    Local aAreaAtu := GetArea()
    Local aStru

    DbSelectArea("SDA")
    aStru := SDA->(DbStruct())

    RestArea(aAreaAtu)
Return aStru

/*=================================================================
Funcao: CVRecExiste
Info: Confere se o campo existe na tabela fisica
*==================================================================*/
Static Function CVRecExiste(cCampo)
Return AScan(CVRecEstrutura(), {|x| AllTrim(x[1]) == cCampo}) > 0

/*=================================================================
Funcao: CVRecHeader
Info: Monta aHeader com os campos da especificacao.
      Campo virtual (so no SX3) tambem entra na grade.
Fernando Pessoa - TecSistem - 19/10/2026
*==================================================================*/
Static Function CVRecHeader(aCampos)
    Local aHeader := {}
    Local aDic    := CVRecSX3Dic()
    Local aStru   := CVRecEstrutura()
    Local nPosF, nPosD, nI, cCampo
    Local nTam, nDec
    Local cTipo, cPic, cF3

    For nI := 1 To Len(aCampos)
        cCampo := aCampos[nI][2]
        nPosF  := AScan(aStru, {|x| AllTrim(x[1]) == cCampo})
        nPosD  := AScan(aDic, {|x| x[1] == cCampo})
        nTam   := 10
        nDec   := 0
        cTipo  := "C"
        cPic   := ""
        cF3    := ""

        If cCampo == "D1_ITEM"
            nTam  := TamSX3("D1_ITEM")[1]
            nDec  := TamSX3("D1_ITEM")[2]
            cTipo := "C"
            cPic  := PesqPict("SD1", "D1_ITEM")
        ElseIf nPosF > 0
            nTam  := aStru[nPosF][3]
            nDec  := aStru[nPosF][4]
            cTipo := aStru[nPosF][2]
            If nPosD > 0
                cPic := aDic[nPosD][2]
                cF3  := aDic[nPosD][3]
            EndIf
        Else
            CVRecDicCampo(cCampo, @nTam, @nDec, @cTipo, @cPic, @cF3)
        EndIf

        If nTam <= 0
            nTam := 10
        EndIf
        If cCampo == "DA_XUSRCF"
            nTam := Max(nTam, 40)
            cPic := "@S40"
        EndIf

        // Fernando Pessoa - TecSistem - 19/10/2026
        // Memo na grade vira texto de uma linha, com largura limitada na tela.
        If cTipo == "M"
            cTipo := "C"
            nTam  := 250
            cPic  := "@S60"
        ElseIf cTipo == "C" .And. nTam > 60
            cPic  := "@S60"
        EndIf

        // Fernando Pessoa - TecSistem - 23/10/2026
        // DA_XOBS grava em maiusculo (pedido do cliente).
        If cCampo == "DA_XOBS"
            If Empty(cPic)
                cPic := "@!"
            ElseIf Left(cPic, 1) == "@" .And. !("!" $ Left(cPic, 3))
                cPic := "@!" + SubStr(cPic, 2)
            EndIf
        EndIf

        aAdd(aHeader, { aCampos[nI][1], cCampo, cPic, nTam, nDec, "", ".T.", cTipo, cF3, "", "" })
    Next nI
Return aHeader

/*=================================================================
Funcao: CVRecDicCampo
Info: Tamanho e tipo no SX3 quando o campo nao esta na tabela fisica.
Fernando Pessoa - TecSistem - 19/10/2026
*==================================================================*/
Static Function CVRecDicCampo(cCampo, nTam, nDec, cTipo, cPic, cF3)
    Local aArea := SX3->(GetArea())

    nTam  := 15
    nDec  := 0
    cTipo := "C"
    cPic  := ""
    cF3   := ""

    SX3->(DbSetOrder(2))
    If SX3->(DbSeek(cCampo)) .And. AllTrim(SX3->X3_ARQUIVO) == "SDA"
        nTam  := SX3->X3_TAMANHO
        nDec  := SX3->X3_DECIMAL
        cTipo := SX3->X3_TIPO
        cPic  := AllTrim(SX3->X3_PICTURE)
        cF3   := AllTrim(SX3->X3_F3)
    EndIf

    SX3->(RestArea(aArea))
Return Nil

/*=================================================================
Funcao: CVRecHdrGrid
Info: Clona aHeader (deep clone via AClone) e faz 2 ajustes so pra
      grid 
  
*==================================================================*/
Static Function CVRecHdrGrid(aHeader)
    Local aGrid := AClone(aHeader)
    Local nPos  := AScan(aGrid, {|x| x[2] == "DA_XCONF"})

    If nPos > 0
        aGrid[nPos][3] := "@BMP"
        aGrid[nPos][8] := "C"
    EndIf
Return aGrid

/*=================================================================
Funcao: CVRecEhMemo
Info: Campo fisico da SDA do tipo Memo.
Fernando Pessoa - TecSistem - 19/10/2026
*==================================================================*/
Static Function CVRecEhMemo(cCampo)
    Local aStru := CVRecEstrutura()
    Local nPos  := AScan(aStru, {|x| AllTrim(x[1]) == cCampo})
Return nPos > 0 .And. aStru[nPos][2] == "M"

/*=================================================================
Funcao: CVRecCarrega
Info: Carrega itens da SDA 
*==================================================================*/
Static Function CVRecCarrega(cTipo, cVal1, cVal2, aHeader, aCols, aRecnos, aCab)
    Local cAlias     := GetNextAlias()
    Local cCampos    := ""
    Local cQuery     := ""
    Local cProc      := ""
    Local cDoc       := ""
    Local cSerie     := ""
    Local cFilSD1    := xFilial("SD1")
    Local nCampos    := Len(aHeader)
    Local aCabNomes  := {"DA_DOC", "DA_SERIE", "DA_DATA", "DA_CLIFOR", "DA_LOJA", "DA_ZUSERI", "DA_XUSRRF"}
    Local nI
    Local cCampo
    Local nTamHawb := 20

    // Fernando Pessoa - TecSistem - 19/10/2026
    // NF+Serie na SDA. Processo alternativo pelo D1_CONHEC (DA_XHAWB e virtual).
    If cTipo == "PROC"
        cProc := StrTran(AllTrim(cVal1), "'", "")
    Else
        cDoc   := StrTran(AllTrim(cVal1), "'", "")
        cSerie := StrTran(AllTrim(cVal2), "'", "")
    EndIf

    aSize(aCols, 0)
    aSize(aRecnos, 0)
    aSize(aCab, 0)

    aAdd(aCab, "")
    aAdd(aCab, "")
    aAdd(aCab, CToD(""))
    aAdd(aCab, cProc)
    aAdd(aCab, "")
    aAdd(aCab, "")
    aAdd(aCab, "")
    aAdd(aCab, "")

    For nI := 1 To nCampos
        cCampo := aHeader[nI][2]
        If cCampo != "D1_ITEM" .And. CVRecExiste(cCampo) .And. !CVRecEhMemo(cCampo)
            cCampos += "SDA." + cCampo + ","
        EndIf
    Next nI

    For nI := 1 To Len(aCabNomes)
        If CVRecExiste(aCabNomes[nI]) .And. !( "SDA." + aCabNomes[nI] + "," $ cCampos )
            cCampos += "SDA." + aCabNomes[nI] + ","
        EndIf
    Next nI

    cQuery := " SELECT " + cCampos + " SDA.R_E_C_N_O_ AS MYRECNO, "
    // Fernando Pessoa - TecSistem - 23/10/2026
    // Item NF 1:1 via DA_NUMSEQ = D1_NUMSEQ (produto repetido na nota).
    cQuery += " ( SELECT MIN(D1.D1_ITEM) FROM " + RetSqlName("SD1") + " D1 "
    cQuery += "   WHERE D1.D_E_L_E_T_ = ' ' "
    cQuery += "   AND D1.D1_FILIAL = '" + cFilSD1 + "' "
    cQuery += "   AND RTRIM(D1.D1_COD) = RTRIM(SDA.DA_PRODUTO) "
    cQuery += "   AND RTRIM(D1.D1_DOC) = RTRIM(SDA.DA_DOC) "
    cQuery += "   AND RTRIM(D1.D1_SERIE) = RTRIM(SDA.DA_SERIE) "
    If CVRecExiste("DA_NUMSEQ")
        cQuery += "   AND RTRIM(SDA.DA_NUMSEQ) <> '' "
        cQuery += "   AND RTRIM(D1.D1_NUMSEQ) = RTRIM(SDA.DA_NUMSEQ) "
    EndIf
    If cTipo == "PROC"
        cQuery += "   AND RTRIM(D1.D1_CONHEC) = '" + cProc + "' "
    EndIf
    cQuery += " ) AS ITEMNF, "
    cQuery += " ( SELECT MIN(D1.D1_CONHEC) FROM " + RetSqlName("SD1") + " D1 "
    cQuery += "   WHERE D1.D_E_L_E_T_ = ' ' "
    cQuery += "   AND D1.D1_FILIAL = '" + cFilSD1 + "' "
    cQuery += "   AND RTRIM(D1.D1_COD) = RTRIM(SDA.DA_PRODUTO) "
    cQuery += "   AND RTRIM(D1.D1_DOC) = RTRIM(SDA.DA_DOC) "
    cQuery += "   AND RTRIM(D1.D1_SERIE) = RTRIM(SDA.DA_SERIE) "
    cQuery += " ) AS CONHEC "
    cQuery += " FROM " + RetSqlName("SDA") + " SDA "
    cQuery += " WHERE SDA.D_E_L_E_T_ = ' ' AND SDA.DA_FILIAL = '" + xFilial("SDA") + "' "
    If cTipo == "NF"
        cQuery += " AND RTRIM(SDA.DA_DOC) = '" + cDoc + "' AND RTRIM(SDA.DA_SERIE) = '" + cSerie + "' "
    ElseIf CVRecExiste("DA_XHAWB")
        // Fernando Pessoa - TecSistem - 30/10/2026
        // Filtro so por DA_XHAWB (igualdade, sem RTRIM/OR EXISTS).
        nTamHawb := TamSX3("DA_XHAWB")[1]
        If nTamHawb <= 0
            nTamHawb := 20
        EndIf
        cQuery += " AND SDA.DA_XHAWB = '" + PadR(cProc, nTamHawb) + "' "
    Else
        cQuery += " AND EXISTS ( "
        cQuery += "   SELECT 1 FROM " + RetSqlName("SD1") + " D1 "
        cQuery += "   WHERE D1.D_E_L_E_T_ = ' ' "
        cQuery += "   AND D1.D1_FILIAL = '" + cFilSD1 + "' "
        cQuery += "   AND RTRIM(D1.D1_COD) = RTRIM(SDA.DA_PRODUTO) "
        cQuery += "   AND RTRIM(D1.D1_DOC) = RTRIM(SDA.DA_DOC) "
        cQuery += "   AND RTRIM(D1.D1_CONHEC) = '" + cProc + "' "
        cQuery += " ) "
    EndIf
    cQuery += " ORDER BY ITEMNF, SDA.DA_DOC, SDA.DA_PRODUTO "

    DbUseArea(.T., "TOPCONN", TCGenQry(,,cQuery), cAlias, .F., .T.)

    If !(cAlias)->(EOF())
        If (cAlias)->(FieldPos("DA_DOC")) > 0
            aCab[1] := AllTrim((cAlias)->DA_DOC)
        EndIf
        If (cAlias)->(FieldPos("DA_SERIE")) > 0
            aCab[2] := AllTrim((cAlias)->DA_SERIE)
        EndIf
        If (cAlias)->(FieldPos("DA_DATA")) > 0
            aCab[3] := CVRecCoerceData((cAlias)->DA_DATA)
        EndIf
        If (cAlias)->(FieldPos("DA_CLIFOR")) > 0
            aCab[5] := AllTrim((cAlias)->DA_CLIFOR)
        EndIf
        If (cAlias)->(FieldPos("DA_LOJA")) > 0
            aCab[6] := AllTrim((cAlias)->DA_LOJA)
        EndIf
        If (cAlias)->(FieldPos("DA_ZUSERI")) > 0
            aCab[7] := AllTrim((cAlias)->DA_ZUSERI)
        EndIf
        If (cAlias)->(FieldPos("DA_XUSRRF")) > 0 .And. Empty(aCab[8])
            aCab[8] := AllTrim(cValToChar((cAlias)->DA_XUSRRF))
        EndIf
        If Empty(aCab[4])
            aCab[4] := AllTrim(cValToChar((cAlias)->CONHEC))
        EndIf
    EndIf

    While !(cAlias)->(EOF())
        aAdd(aCols, Array(nCampos + 1))
        For nI := 1 To nCampos
            cCampo := aHeader[nI][2]
            If cCampo == "DA_XCONF"
                aCols[Len(aCols), nI] := oBmpConfNo
                If (cAlias)->(FieldPos(cCampo)) > 0 .And. CVRecEhConferido((cAlias)->(FieldGet(FieldPos(cCampo))))
                    aCols[Len(aCols), nI] := oBmpConfOK
                EndIf
            ElseIf cCampo == "D1_ITEM"
                aCols[Len(aCols), nI] := AllTrim(cValToChar((cAlias)->ITEMNF))
            ElseIf cCampo == "DA_XUSRCF"
                If (cAlias)->(FieldPos(cCampo)) > 0
                    aCols[Len(aCols), nI] := CVRecUsrDsp((cAlias)->(FieldGet(FieldPos(cCampo))))
                Else
                    aCols[Len(aCols), nI] := ""
                EndIf
            ElseIf (cAlias)->(FieldPos(cCampo)) > 0
                aCols[Len(aCols), nI] := (cAlias)->(FieldGet(FieldPos(cCampo)))
            Else
                aCols[Len(aCols), nI] := CVRecVazio(aHeader[nI][8])
            EndIf
        Next nI
        aCols[Len(aCols), nCampos + 1] := .F.
        aAdd(aRecnos, (cAlias)->MYRECNO)

        If Len(aCab) >= 8 .And. Empty(aCab[8]) .And. (cAlias)->(FieldPos("DA_XUSRRF")) > 0
            aCab[8] := AllTrim(cValToChar((cAlias)->DA_XUSRRF))
        EndIf

        (cAlias)->(DbSkip())
    End
    (cAlias)->(DbCloseArea())

    If Len(aRecnos) > 0
        CVRecPreencheVirt(aHeader, aCols, aRecnos)
        aCab[7] := CVRecNomeUser(aCab[7], aRecnos[1])
    EndIf
Return

/*=================================================================
Funcao: CVRecPreencheVirt
Info: Preenche colunas que so existem no SX3, com o X3_RELACAO.
Fernando Pessoa - TecSistem - 19/10/2026
*==================================================================*/
Static Function CVRecPreencheVirt(aHeader, aCols, aRecnos)
    Local aArea := GetArea()
    Local nI, nJ, cCampo

    DbSelectArea("SDA")
    For nI := 1 To Len(aRecnos)
        SDA->(DbGoTo(aRecnos[nI]))
        For nJ := 1 To Len(aHeader)
            cCampo := aHeader[nJ][2]
            If cCampo == "D1_ITEM" .Or. cCampo == "DA_XCONF"
                Loop
            EndIf
            If SDA->(FieldPos(cCampo)) > 0
                If CVRecEhMemo(cCampo)
                    aCols[nI, nJ] := PadR(AllTrim(cValToChar(SDA->(FieldGet(FieldPos(cCampo))))), aHeader[nJ][4])
                EndIf
                Loop
            EndIf
            aCols[nI, nJ] := CVRecAjusta(CVRecEvalRel(cCampo), aHeader[nJ][8])
        Next nJ
    Next nI

    RestArea(aArea)
Return Nil

/*=================================================================
Funcao: CVRecEvalRel
Info: Executa o X3_RELACAO do campo virtual com a SDA posicionada.
Fernando Pessoa - TecSistem - 19/10/2026
*==================================================================*/
Static Function CVRecEvalRel(cCampo)
    Local xRet   := ""
    Local cRel   := ""
    Local aSx3   := SX3->(GetArea())
    Local bErro  := Nil

    // Fernando Pessoa - TecSistem - 19/10/2026
    // Campos conhecidos sem macro; o X3_RELACAO deles depende de posicionamento.
    Do Case
        Case cCampo == "DA_ZDESC"
            Return AllTrim(Posicione("SB1", 1, xFilial("SB1") + SDA->DA_PRODUTO, "B1_DESC"))
        Case cCampo == "DA_XUM"
            Return AllTrim(Posicione("SB1", 1, xFilial("SB1") + SDA->DA_PRODUTO, "B1_UM"))
        Case cCampo == "DA_XHAWB"
            // Fernando Pessoa - TecSistem - 29/10/2026
            // Campo real: usa o gravado; vazio cai no D1_CONHEC (SDA antiga).
            If SDA->(FieldPos("DA_XHAWB")) > 0
                xRet := AllTrim(SDA->DA_XHAWB)
            EndIf
            If Empty(xRet)
                xRet := AllTrim(Posicione("SD1", 2, xFilial("SD1") + SDA->DA_PRODUTO + SDA->DA_DOC, "D1_CONHEC"))
            EndIf
            Return xRet
        Case cCampo == "DA_CRDTVLL"
            Return Posicione("SB8", 3, SDA->DA_FILIAL + SDA->DA_PRODUTO + SDA->DA_LOCAL + SDA->DA_LOTECTL, "B8_DTVALID")
    EndCase

    SX3->(DbSetOrder(2))
    If SX3->(DbSeek(cCampo)) .And. AllTrim(SX3->X3_ARQUIVO) == "SDA"
        cRel := AllTrim(SX3->X3_RELACAO)
    EndIf
    SX3->(RestArea(aSx3))

    If !Empty(cRel)
        Private INCLUI := .F.
        Private ALTERA := .T.
        bErro := ErrorBlock({|oErr| Break(oErr)})
        Begin Sequence
            DbSelectArea("SDA")
            xRet := &(cRel)
        Recover
            xRet := ""
        End Sequence
        ErrorBlock(bErro)
    EndIf
Return xRet

/*=================================================================
Funcao: CVRecNomeUser
Info: Nome completo do usuario de inclusao.
Fernando Pessoa - TecSistem - 19/10/2026
*==================================================================*/
Static Function CVRecNomeUser(cCod, nRecno)
    Local cNome := ""
    Local cLgi  := ""

    If !Empty(cCod) .And. FindFunction("USRFULLNAME")
        cNome := AllTrim(USRFULLNAME(AllTrim(cCod)))
    EndIf
    If Empty(cNome)
        cNome := AllTrim(cValToChar(cCod))
    EndIf

    If Empty(cNome) .And. nRecno > 0 .And. CVRecExiste("DA_USERLGI") .And. FindFunction("USRFULLNAME")
        DbSelectArea("SDA")
        SDA->(DbGoTo(nRecno))
        cLgi := SDA->DA_USERLGI
        If !Empty(cLgi)
            cNome := AllTrim(USRFULLNAME(AllTrim(SubStr(EMBARALHA(cLgi, 1), 3, 6))))
        EndIf
    EndIf
Return cNome

/*=================================================================
Funcao: CVRecVazio
*==================================================================*/
Static Function CVRecVazio(cTipo)
    Local xRet := ""

    Do Case
        Case cTipo == "N"
            xRet := 0
        Case cTipo == "D"
            xRet := CToD("")
        Case cTipo == "L"
            xRet := .F.
        Otherwise
            xRet := ""
    EndCase
Return xRet

/*=================================================================
Funcao: CVRecAjusta
*==================================================================*/
Static Function CVRecAjusta(uVal, cTipo)
    Local xRet := uVal

    Do Case
        Case cTipo == "D"
            xRet := CVRecCoerceData(uVal)
        Case cTipo == "N"
            xRet := CVRecCoage(uVal, "N")
            If ValType(xRet) != "N"
                xRet := 0
            EndIf
        Case cTipo == "L"
            xRet := CVRecCoage(uVal, "L")
        Otherwise
            xRet := AllTrim(cValToChar(uVal))
    EndCase
Return xRet

/*=================================================================
Funcao: CVRecEhVerdadeiro
*==================================================================*/
Static Function CVRecEhVerdadeiro(cVal)
Return AScan({"S", "T", ".T.", "TRUE", "SIM", "1"}, cVal) > 0

/*=================================================================
Funcao: CVRecEhConferido
*==================================================================*/
Static Function CVRecEhConferido(uVal)
    Local lRet := .F.

    If ValType(uVal) == "L"
        lRet := uVal
    ElseIf ValType(uVal) == "C"
        lRet := CVRecEhVerdadeiro(Upper(AllTrim(uVal)))
    ElseIf ValType(uVal) == "O"
        lRet := (uVal == oBmpConfOK)
    EndIf
Return lRet

/*=================================================================
Funcao: CVRecCoage
*==================================================================*/
Static Function CVRecCoage(uVal, cTipo)
    Local uRet := uVal

    Do Case
        Case cTipo == "D" .And. ValType(uVal) <> "D"
            uRet := CToD(AllTrim(cValToChar(uVal)))
        Case cTipo == "N" .And. ValType(uVal) <> "N"
            uRet := Val(AllTrim(cValToChar(uVal)))
        Case cTipo == "L" .And. ValType(uVal) <> "L"
            uRet := CVRecEhVerdadeiro(Upper(AllTrim(cValToChar(uVal))))
        Case cTipo == "C" .And. ValType(uVal) <> "C"
            uRet := cValToChar(uVal)
    EndCase
Return uRet

/*=================================================================
Funcao: CVRecCoerceData
*==================================================================*/
Static Function CVRecCoerceData(uVal)
    Local dRet := CToD("")
    Local cVal

    If ValType(uVal) == "D"
        dRet := uVal
    ElseIf ValType(uVal) == "C"
        cVal := AllTrim(uVal)
        If Len(cVal) == 8
            dRet := STOD(cVal)
        ElseIf !Empty(cVal)
            dRet := CToD(cVal)
        EndIf
    EndIf
Return dRet

/*=================================================================
Funcao: CVRecDataTxt
*==================================================================*/
Static Function CVRecDataTxt(dData)
    Local cRet := ""

    If ValType(dData) == "D" .And. !Empty(dData)
        cRet := DToC(dData)
    EndIf
Return cRet

/*=================================================================
Funcao: CVRecTela
*==================================================================*/
Static Function CVRecTela(aParam)
    Local aAreaAtu    := GetArea()
    Local oDlg, oMsNew
    Local oBtnConf, oBtnCanc, oBtnOrdPV, oBtnOrdProd, oBtnMarca
    Local cTipo       := aParam[1]
    Local cVal1       := aParam[2]
    Local cVal2       := aParam[3]
    Local aCampos     := CVRecCampos()
    Local aHeader     := CVRecHeader(aCampos)
    Local aHeaderGrid := CVRecHdrGrid(aHeader)
    Local aAlter      := {}
    Local aCols       := {}
    Local aColsOrig
    Local aRecnos     := {}
    Local aCab        := {}
    Local nPosConf
    Local bDuplo
    Local nI
    Local lTemConf    := .F.
    Local lTudoConf   := .F.
    Local lVisual     := Len(aParam) >= 4 .And. ValType(aParam[4]) == "L" .And. aParam[4]
    Local nPosQtd     := 0
    Local nPosOri     := 0
    Local nEstilo     := GD_UPDATE
    Local cTitulo     := "Conferencia de Recebimento de Importacao"
    Local cNomeForn   := ""
    Local nLinBtn     := 056
    Local nLinGrid    := 076
    Local cObsCab     := Space(250)
    Local oGetObs
    Local nColObs     := 0
    Local nLargBox    := 240
    Local nLargCab    := 0
    Local nTamObs     := 250

    Local aTamanho    := MsAdvSize()
    Local nDlgWidth   := aTamanho[5]
    Local nDlgHeight  := aTamanho[6]
    // Fernando Pessoa - TecSistem - 20/10/2026
    // Area util dos controles; a dialog usa o dobro (aTamanho[5] e [6]).
    Local nAreaLarg   := aTamanho[3]
    Local nAreaAlt    := aTamanho[4]

    For nI := 1 To Len(aCampos)
        If aCampos[nI][3]
            aAdd(aAlter, aCampos[nI][2])
        EndIf
    Next nI

    // Fernando Pessoa - TecSistem - 21/10/2026
    // Barra de processamento enquanto os itens sao carregados.
    Processa({|| CVRecCarrega(cTipo, cVal1, cVal2, aHeader, aCols, aRecnos, aCab)}, "Processando", "Carregando itens do processo...", .F.)

    If Len(aCols) == 0
        MsgAlert("Nao foram localizados itens para o processo informado.", "Atencao")
        RestArea(aAreaAtu)
        Return
    EndIf

    // nPosConf pode vir 0 se DA_XCONF nao existir neste ambiente.
    nPosConf := AScan(aHeader, {|x| x[2] == "DA_XCONF"})
    nPosQtd  := AScan(aHeader, {|x| x[2] == "DA_XQTDREC"})
    nPosOri  := AScan(aHeader, {|x| x[2] == "DA_QTDORI"})

    // Fernando Pessoa - TecSistem - 21/10/2026
    // Qtd. Receb. inicia com a Qtd Original quando ainda nao foi informada
    // e o item nao foi conferido.
    If nPosQtd > 0 .And. nPosOri > 0
        For nI := 1 To Len(aCols)
            If CVRecCoage(aCols[nI, nPosQtd], "N") == 0 .And. ;
                    (nPosConf == 0 .Or. !CVRecEhConferido(aCols[nI, nPosConf]))
                aCols[nI, nPosQtd] := CVRecCoage(aCols[nI, nPosOri], "N")
            EndIf
        Next nI
    EndIf

    aColsOrig := AClone(aCols)

    If nPosConf > 0
        lTudoConf := .T.
        For nI := 1 To Len(aCols)
            If CVRecEhConferido(aCols[nI, nPosConf])
                lTemConf := .T.
            Else
                lTudoConf := .F.
            EndIf
        Next nI
    EndIf

    // Fernando Pessoa - TecSistem - 21/10/2026
    // Processo todo conferido abre somente para visualizacao.
    If !lVisual .And. lTudoConf
        MsgInfo("Todos os itens do processo " + aCab[4] + " ja foram conferidos." + CRLF + "A tela sera aberta somente para visualizacao.", "Conferencia de Recebimento")
        lVisual := .T.
    EndIf

    If !lVisual .And. lTemConf
        If !MsgYesNo("ATENCAO: O processo " + aCab[4] + " ja tem dados preenchidos." + CRLF + "Deseja continuar?", "Conferencia de Recebimento")
            RestArea(aAreaAtu)
            Return
        EndIf
    EndIf

    If lVisual
        aAlter  := {}
        nEstilo := 0
        cTitulo += " - Visualizacao"
    EndIf

    cNomeForn := AllTrim(Posicione("SA2", 1, xFilial("SA2") + aCab[5] + aCab[6], "A2_NOME"))

    // Fernando Pessoa - TecSistem - 29/10/2026
    // Observacao geral (DA_XOBSP): cabecalho em visualizacao e edicao, so leitura.
    If CVRecExiste("DA_XOBSP")
        nTamObs := TamSX3("DA_XOBSP")[1]
        If nTamObs <= 0
            nTamObs := 250
        EndIf
        cObsCab := PadR(CVRecGetObs(CVRec1Rec(aRecnos, aHeader, aCols)), nTamObs)
    EndIf

    nColObs := nAreaLarg - nLargBox - 008
    If nColObs < 280
        nColObs := 280
    EndIf
    nLargCab := nColObs - 012
    If nLargCab < 200
        nLargCab := 200
    EndIf
    If nLinBtn < 064
        nLinBtn  := 064
        nLinGrid := 084
    EndIf

    DEFINE MSDIALOG oDlg TITLE cTitulo FROM 0,0 TO nDlgHeight,nDlgWidth PIXEL
    oDlg:lMaximized := .T.

    @ 006,006 SAY "Processo: " + aCab[4] + "   Data: " + CVRecDataTxt(aCab[3]) SIZE nLargCab,008 OF oDlg PIXEL
    @ 018,006 SAY "Fornecedor: " + aCab[5] + "/" + aCab[6] + " - " + cNomeForn SIZE nLargCab,008 OF oDlg PIXEL
    @ 030,006 SAY "Usuario Inclusao: " + aCab[7] SIZE nLargCab,008 OF oDlg PIXEL

    // Fernando Pessoa - TecSistem - 26/10/2026
    // Cabecalho do conferente final, so quando o processo foi encerrado.
    If Len(aCab) >= 8 .And. !Empty(AllTrim(cValToChar(aCab[8])))
        @ 042,006 SAY "Usuario Recebimento Final - " + CVRecUsrDsp(aCab[8]) SIZE nLargCab,008 OF oDlg PIXEL
        nLinBtn  := 068
        nLinGrid := 088
    EndIf

    // Fernando Pessoa - TecSistem - 29/10/2026
    @ 006, nColObs SAY "Observacao geral do processo:" SIZE nLargBox,008 OF oDlg PIXEL
    @ 016, nColObs GET oGetObs VAR cObsCab MEMO SIZE nLargBox,044 OF oDlg PIXEL WHEN .F.
    oGetObs:lReadOnly := .T.

    If lVisual
        @ nLinBtn,006 BUTTON oBtnCanc PROMPT "Fechar" SIZE 060,014 OF oDlg PIXEL ACTION oDlg:End()
    Else
        @ nLinBtn,006 BUTTON oBtnConf PROMPT "Confirma" SIZE 060,014 OF oDlg PIXEL ;
            ACTION CVRecConfirma(oMsNew, aHeader, aColsOrig, aRecnos, aCab, oDlg)

        @ nLinBtn,070 BUTTON oBtnCanc PROMPT "Cancela" SIZE 060,014 OF oDlg PIXEL ACTION oDlg:End()
    EndIf

    @ nLinBtn,134 BUTTON oBtnOrdPV PROMPT "Ordenar PV Pend." SIZE 080,014 OF oDlg PIXEL ;
        ACTION CVRecOrdena(oMsNew, aHeader, "DA_XPV", aColsOrig, aRecnos)

    @ nLinBtn,218 BUTTON oBtnOrdProd PROMPT "Ordenar Produto" SIZE 080,014 OF oDlg PIXEL ;
        ACTION CVRecOrdena(oMsNew, aHeader, "DA_PRODUTO", aColsOrig, aRecnos)

    // Fernando Pessoa - TecSistem - 21/10/2026
    If !lVisual .And. nPosConf > 0
        @ nLinBtn,302 BUTTON oBtnMarca PROMPT "Marcar/Desmarcar Todos" SIZE 090,014 OF oDlg PIXEL ;
            ACTION CVRecMarcaTodos(oMsNew, nPosConf, aHeader)
    EndIf

    // Grid criada por ultimo (criar antes dos demais controles faz nao ser desenhada).
    oMsNew := MsNewGetDados():New(nLinGrid, 006, nAreaAlt - 006, nAreaLarg - 006,;
                                  nEstilo,;
                                  "AllwaysTrue()",;
                                  "AllwaysTrue()",;
                                  "",;
                                  aAlter,;
                                  ,;
                                  999,;
                                  ,;
                                  ,;
                                  ,;
                                  oDlg,;
                                  aHeaderGrid,;
                                  aCols)

    // Fernando Pessoa - TecSistem - 15/10/2026
    // Duplo clique so alterna Conferido quando a coluna clicada e DA_XCONF.
    If nPosConf > 0 .And. !lVisual
        bDuplo := oMsNew:oBrowse:bLDblClick
        oMsNew:oBrowse:bLDblClick := {|| CVRecDuplo(oMsNew, nPosConf, bDuplo, aHeader)}
    EndIf

    ACTIVATE MSDIALOG oDlg CENTERED

    RestArea(aAreaAtu)
Return

/*=================================================================
Funcao: CVRecDuplo
Info: Alterna Conferido apenas na coluna DA_XCONF.
Fernando Pessoa - TecSistem - 15/10/2026
*==================================================================*/
Static Function CVRecDuplo(oMsNew, nPosConf, bDuplo, aHeader)
    Local nCol := CVRecColuna(oMsNew:oBrowse)
    Local nPosUsr := 0

    If nCol == nPosConf .And. oMsNew:nAt > 0 .And. oMsNew:nAt <= Len(oMsNew:aCols)
        oMsNew:aCols[oMsNew:nAt, nPosConf] := Iif(oMsNew:aCols[oMsNew:nAt, nPosConf] == oBmpConfOK, oBmpConfNo, oBmpConfOK)
        If ValType(aHeader) == "A"
            nPosUsr := AScan(aHeader, {|x| x[2] == "DA_XUSRCF"})
        EndIf
        If nPosUsr > 0
            If CVRecEhConferido(oMsNew:aCols[oMsNew:nAt, nPosConf])
                oMsNew:aCols[oMsNew:nAt, nPosUsr] := CVRecUsrDsp(CVRecUsrNom())
            Else
                oMsNew:aCols[oMsNew:nAt, nPosUsr] := ""
            EndIf
        EndIf
        oMsNew:Refresh()
    ElseIf ValType(bDuplo) == "B"
        Eval(bDuplo)
    EndIf
Return Nil

/*=================================================================
Funcao: CVRecMarcaTodos
Info: Se todos estao marcados, desmarca todos; senao, marca todos.
Fernando Pessoa - TecSistem - 21/10/2026
*==================================================================*/
Static Function CVRecMarcaTodos(oMsNew, nPosConf, aHeader)
    Local lTodos := .T.
    Local nI
    Local nPosUsr := 0
    Local cNome := ""

    If ValType(aHeader) == "A"
        nPosUsr := AScan(aHeader, {|x| x[2] == "DA_XUSRCF"})
    EndIf
    cNome := CVRecUsrDsp(CVRecUsrNom())

    For nI := 1 To Len(oMsNew:aCols)
        If !CVRecEhConferido(oMsNew:aCols[nI, nPosConf])
            lTodos := .F.
            Exit
        EndIf
    Next nI

    For nI := 1 To Len(oMsNew:aCols)
        oMsNew:aCols[nI, nPosConf] := Iif(lTodos, oBmpConfNo, oBmpConfOK)
        If nPosUsr > 0
            If lTodos
                oMsNew:aCols[nI, nPosUsr] := ""
            ElseIf Empty(AllTrim(cValToChar(oMsNew:aCols[nI, nPosUsr])))
                oMsNew:aCols[nI, nPosUsr] := cNome
            EndIf
        EndIf
    Next nI

    oMsNew:Refresh()
Return Nil

/*=================================================================
Funcao: CVRecColuna
Info: Coluna atual do browse da grid.
Fernando Pessoa - TecSistem - 15/10/2026
*==================================================================*/
Static Function CVRecColuna(oBrw)
    Local nCol := 0

    If ValType(oBrw) == "O"
        If AttIsMember(oBrw, "NCOLPOS")
            nCol := oBrw:nColPos
        ElseIf AttIsMember(oBrw, "NCOL")
            nCol := oBrw:nCol
        EndIf
        If nCol == 0
            BEGIN SEQUENCE
                nCol := oBrw:ColPos()
            RECOVER
                nCol := 0
            END SEQUENCE
        EndIf
    EndIf
Return nCol

/*=================================================================
Funcao: CVRecOrdena
Info: Reordena aCols pelo campo informado e redesenha a grid.
*==================================================================*/
Static Function CVRecOrdena(oMsNew, aHeader, cCampo, aColsOrig, aRecnos)
    Local nPos := AScan(aHeader, {|x| x[2] == cCampo})
    Local aJunto := {}
    Local nI

    If nPos == 0
        Return
    EndIf

    // Fernando Pessoa - TecSistem - 16/10/2026
    // aColsOrig e aRecnos acompanham a ordem da grid (comparacao e gravacao por linha).
    If ValType(aColsOrig) == "A" .And. ValType(aRecnos) == "A" .And. ;
            Len(aColsOrig) == Len(oMsNew:aCols) .And. Len(aRecnos) == Len(oMsNew:aCols)
        For nI := 1 To Len(oMsNew:aCols)
            aAdd(aJunto, {oMsNew:aCols[nI], aColsOrig[nI], aRecnos[nI]})
        Next nI
        ASort(aJunto,,, {|x, y| CVRecMenor(x[1][nPos], y[1][nPos])})
        For nI := 1 To Len(aJunto)
            oMsNew:aCols[nI] := aJunto[nI][1]
            aColsOrig[nI]    := aJunto[nI][2]
            aRecnos[nI]      := aJunto[nI][3]
        Next nI
    Else
        ASort(oMsNew:aCols,,, {|x, y| CVRecMenor(x[nPos], y[nPos])})
    EndIf

    oMsNew:Refresh()
Return

/*=================================================================
Funcao: CVRecMenor
*==================================================================*/
Static Function CVRecMenor(uA, uB)
Return cValToChar(uA) < cValToChar(uB)

/*=================================================================
Funcao: CVRecConfirma
*==================================================================*/
Static Function CVRecConfirma(oMsNew, aHeader, aColsOrig, aRecnos, aCab, oDlg)
    Local aCols      := oMsNew:aCols
    Local nQtdCampos := Len(aHeader)
    Local nPosConf   := AScan(aHeader, {|x| x[2] == "DA_XCONF"})
    Local nPosQtd    := AScan(aHeader, {|x| x[2] == "DA_XQTDREC"})
    Local nPosProd   := AScan(aHeader, {|x| x[2] == "DA_PRODUTO"})
    Local lTudoConf  := .T.
    Local nOk        := 0
    Local lConf, nQtd
    Local nI
    Local aColsTransf := {}
    Local aCabTransf  := {}
    Local aHeadTransf := {}
    Local aJaConf     := {}

    If Len(aCols) <> Len(aColsOrig) .Or. Len(aCols) <> Len(aRecnos)
        MsgAlert("A grid foi alterada de forma inesperada. Feche e abra a tela novamente.", "Atencao")
        Return
    EndIf

    // --- Regra 2: conferido com quantidade recebida zero (pula se o campo nao existir) ---
    If nPosConf > 0 .And. nPosQtd > 0
        For nI := 1 To Len(aCols)
            lConf := CVRecEhConferido(aCols[nI, nPosConf])
            nQtd  := CVRecCoage(aCols[nI, nPosQtd], aHeader[nPosQtd][8])

            If lConf .And. nQtd == 0
                If !MsgYesNo("ATENCAO: O item " + Iif(nPosProd > 0, AllTrim(cValToChar(aCols[nI, nPosProd])), cValToChar(nI)) + " teve seu recebimento confirmado, mas esta com quantidade zero." + CRLF + "Tem certeza?", "Conferencia de Recebimento")
                    Return
                EndIf
            EndIf

            If !lConf
                lTudoConf := .F.
            EndIf
        Next nI
    Else
        lTudoConf := .F.
    EndIf

    // --- Regras 3 e 4 do documento: mantidas comentadas a pedido da
    //     especificacao. Bloqueiam alterar item ja conferido/ja com qtd:
    // For nI := 1 To Len(aCols)
    //     If CVRecEhConferido(aColsOrig[nI, nPosConf]) .And. !(aCols[nI, nPosConf] == aColsOrig[nI, nPosConf])
    //         MsgAlert("Item " + AllTrim(cValToChar(aCols[nI, nPosProd])) + " ja foi conferido e nao pode ser alterado.", "Atencao")
    //         Return
    //     EndIf
    //     If !Empty(aColsOrig[nI, nPosQtd]) .And. !(aCols[nI, nPosQtd] == aColsOrig[nI, nPosQtd])
    //         MsgAlert("Item " + AllTrim(cValToChar(aCols[nI, nPosProd])) + " ja teve a quantidade recebida preenchida e nao pode ser alterada.", "Atencao")
    //         Return
    //     EndIf
    // Next nI

    // --- Grava (RecLock) so' as linhas alteradas ---
    For nI := 1 To Len(aCols)
        If CVRecRowChanged(aCols[nI], aColsOrig[nI], nQtdCampos)
            If CVRecGravaLinha(aRecnos[nI], aHeader, aCols[nI])
                nOk++
            EndIf
        EndIf
    Next nI

    // Fernando Pessoa - TecSistem - 26/10/2026
    // Conferente final so no encerramento de todos os itens.
    If lTudoConf
        CVRecGrvRF(aRecnos)
        If Len(aCab) >= 8
            aCab[8] := CVRecUsrNom()
        EndIf
    EndIf

    // --- Encerramento: ocorrencia, e-mail e transferencia ---
    If lTudoConf
        // Fernando Pessoa - TecSistem - 21/10/2026
        // Antes do e-mail e da pergunta de transferencia.
        CVRecOcorrenc(aRecnos, aHeader, aCols)

        If MsgYesNo("ATENCAO: Todos os itens foram conferidos com sucesso." + CRLF + "Este recebimento sera encerrado." + CRLF + "Deseja enviar e-mail informando a conclusao deste recebimento?", "Conferencia de Recebimento")
            CVRecEnviaMail(aCab, aHeader, oMsNew:aCols, aRecnos)
        EndIf
    EndIf

    // Fernando Pessoa - TecSistem - 16/10/2026
    // A pergunta aparece mesmo sem item novo. Quem ja abriu conferido
    // nao entra na grade e vai para o log.
    aJaConf := {}
    For nI := 1 To Len(aCols)
        aAdd(aJaConf, nPosConf > 0 .And. CVRecEhConferido(aColsOrig[nI, nPosConf]))
    Next nI

    // Fernando Pessoa - TecSistem - 15/10/2026
    // Fecha a conferencia e, se o usuario confirmar, abre a transferencia
    If MsgYesNo("Deseja ja realizar as transferencias?", "Conferencia de Recebimento")
        aColsTransf := AClone(aCols)
        aCabTransf := AClone(aCab)
        aHeadTransf := AClone(aHeader)
        oDlg:End()
        CVRecAbreTransf(aHeadTransf, aColsTransf, aCabTransf, aJaConf)
        Return
    EndIf

    oDlg:End()
Return

/*=================================================================
Funcao: CVRecAbreTransf
Info: Monta os itens conferidos na tela e abre a transferencia.
Fernando Pessoa - TecSistem - 15/10/2026
*==================================================================*/
Static Function CVRecAbreTransf(aHeader, aCols, aCab, aJaConf)

    Local aItens   := {}
    Local nPosProd := AScan(aHeader, {|x| x[2] == "DA_PRODUTO"})
    Local nPosDesc := AScan(aHeader, {|x| x[2] == "DA_ZDESC"})
    Local nPosUM   := AScan(aHeader, {|x| x[2] == "DA_XUM"})
    Local nPosLote := AScan(aHeader, {|x| x[2] == "DA_LOTECTL"})
    Local nPosVal  := AScan(aHeader, {|x| x[2] == "DA_CRDTVLL"})
    Local nPosQtd  := AScan(aHeader, {|x| x[2] == "DA_XQTDREC"})
    Local nPosOri  := AScan(aHeader, {|x| x[2] == "DA_QTDORI"})
    Local nPosConf := AScan(aHeader, {|x| x[2] == "DA_XCONF"})
    Local nPosItem := AScan(aHeader, {|x| x[2] == "D1_ITEM"})
    Local nPosDoc  := AScan(aHeader, {|x| x[2] == "DA_DOC"})
    Local nI, nQtd, nRec, nOri, cHawb, lJaConf, cDoc, cItem

    cHawb := ""
    lJaConf := .F.
    cDoc := ""
    cItem := ""
    If ValType(aCab) == "A" .And. Len(aCab) >= 1
        cDoc := AllTrim(cValToChar(aCab[1]))
    EndIf
    If ValType(aCab) == "A" .And. Len(aCab) >= 4
        cHawb := AllTrim(cValToChar(aCab[4]))
    EndIf

    For nI := 1 To Len(aCols)
        nQtd := 0
        nRec := 0
        nOri := 0
        lJaConf := .F.
        // Fernando Pessoa - TecSistem - 26/10/2026
        // Qtd da transferencia: menor entre recebida digitada e original.
        If nPosQtd > 0
            nRec := CVRecCoage(aCols[nI, nPosQtd], aHeader[nPosQtd][8])
        EndIf
        If nPosOri > 0
            nOri := CVRecCoage(aCols[nI, nPosOri], aHeader[nPosOri][8])
        EndIf
        nQtd := nRec
        If nOri > 0 .And. nRec > nOri
            nQtd := nOri
        EndIf
        If ValType(aJaConf) == "A" .And. nI <= Len(aJaConf) .And. ValType(aJaConf[nI]) == "L"
            lJaConf := aJaConf[nI]
        EndIf
        cItem := ""
        If nPosItem > 0
            cItem := AllTrim(cValToChar(aCols[nI, nPosItem]))
        EndIf
        cDoc := ""
        If nPosDoc > 0
            cDoc := AllTrim(cValToChar(aCols[nI, nPosDoc]))
        ElseIf ValType(aCab) == "A" .And. Len(aCab) >= 1
            cDoc := AllTrim(cValToChar(aCab[1]))
        EndIf

        aAdd(aItens, {;
            Iif(nPosProd > 0, AllTrim(cValToChar(aCols[nI, nPosProd])), ""),;
            Iif(nPosDesc > 0, AllTrim(cValToChar(aCols[nI, nPosDesc])), ""),;
            Iif(nPosUM   > 0, AllTrim(cValToChar(aCols[nI, nPosUM])), ""),;
            Iif(nPosLote > 0, AllTrim(cValToChar(aCols[nI, nPosLote])), ""),;
            Iif(nPosVal  > 0, CVRecCoerceData(aCols[nI, nPosVal]), CToD("")),;
            nQtd,;
            Iif(nPosConf > 0, CVRecEhConferido(aCols[nI, nPosConf]), .F.),;
            lJaConf,;
            cDoc,;
            .F.,;
            cItem;
            })
    Next nI

    U_MT261Rec(aItens, cHawb)

Return

/*=================================================================
Funcao: CVRecRowChanged
Info: Compara aAtual/aOrig ate nQtdCampos.
*==================================================================*/
Static Function CVRecRowChanged(aAtual, aOrig, nQtdCampos)
    Local lMudou := .F.
    Local nI

    For nI := 1 To nQtdCampos
        If !(aAtual[nI] == aOrig[nI])
            lMudou := .T.
            Exit
        EndIf
    Next nI
Return lMudou

/*=================================================================
Funcao: CVRecGravaLinha
Info: Grava RecLock
*==================================================================*/
Static Function CVRecGravaLinha(nRecno, aHeader, aLinha)
    Local aAreaAtu := GetArea()
    Local lOk      := .F.
    Local nI
    Local nPosConf := 0
    Local nTamUsr  := 40
    Local lConf    := .F.

    If nRecno > 0
        DbSelectArea("SDA")
        DbGoTo(nRecno)

        RecLock("SDA", .F.)
        For nI := 1 To Len(aHeader)
            // Fernando Pessoa - TecSistem - 19/10/2026
            // Coluna virtual e Item NF nao sao gravados na SDA.
            If SDA->(FieldPos(aHeader[nI][2])) <= 0
                Loop
            EndIf
            // Fernando Pessoa - TecSistem - 26/10/2026
            // DA_XUSRCF / DA_XUSRRF sao gravados pela rotina, nao pela grade.
            If aHeader[nI][2] == "DA_XUSRCF" .Or. aHeader[nI][2] == "DA_XUSRRF"
                Loop
            EndIf
            // Fernando Pessoa - TecSistem - 29/10/2026
            // Nota Fiscal e chave da SDA; a grade so exibe.
            If aHeader[nI][2] == "DA_DOC"
                Loop
            EndIf
            If aHeader[nI][2] == "DA_XCONF"
                SDA->(FieldPut(FieldPos("DA_XCONF"), CVRecEhConferido(aLinha[nI])))
            ElseIf aHeader[nI][2] == "DA_XOBS"
                // Fernando Pessoa - TecSistem - 23/10/2026
                SDA->(FieldPut(FieldPos("DA_XOBS"), Upper(AllTrim(cValToChar(aLinha[nI])))))
            ElseIf CVRecEhMemo(aHeader[nI][2])
                SDA->(FieldPut(FieldPos(aHeader[nI][2]), AllTrim(cValToChar(aLinha[nI]))))
            Else
                SDA->(FieldPut(FieldPos(aHeader[nI][2]), CVRecCoage(aLinha[nI], aHeader[nI][8])))
            EndIf
        Next nI

        // Fernando Pessoa - TecSistem - 26/10/2026
        nPosConf := AScan(aHeader, {|x| x[2] == "DA_XCONF"})
        If nPosConf > 0 .And. SDA->(FieldPos("DA_XUSRCF")) > 0
            lConf := CVRecEhConferido(aLinha[nPosConf])
            nTamUsr := Len(SDA->DA_XUSRCF)
            If nTamUsr <= 0
                nTamUsr := 40
            EndIf
            If lConf
                SDA->DA_XUSRCF := PadR(CVRecUsrNom(), nTamUsr)
            Else
                SDA->DA_XUSRCF := Space(nTamUsr)
            EndIf
        EndIf

        MsUnlock()

        lOk := .T.
    EndIf

    RestArea(aAreaAtu)
Return lOk

/*=================================================================
Funcao: CVRecUsrNom
Info: Login do cadastro (PswRet posicao 2), ex.: tecsistem.
Fernando Pessoa - TecSistem - 28/10/2026
*==================================================================*/
Static Function CVRecUsrNom()
    Local cLogin As Character
    Local aUsr As Array
    Local nSav As Numeric

    cLogin := ""
    aUsr := {}
    nSav := 0

    BEGIN SEQUENCE
        nSav := PswOrder()
        PswOrder(1)
        If PswSeek(RetCodUsr(), .T.)
            aUsr := PswRet(1)
        EndIf
    END SEQUENCE
    If nSav > 0
        BEGIN SEQUENCE
            PswOrder(nSav)
        END SEQUENCE
    EndIf

    If ValType(aUsr) == "A" .And. Len(aUsr) > 0
        If ValType(aUsr[1]) == "A"
            aUsr := aUsr[1]
        EndIf
        If ValType(aUsr) == "A" .And. Len(aUsr) >= 2
            cLogin := AllTrim(cValToChar(aUsr[2]))
        EndIf
    EndIf

    If Empty(cLogin) .Or. " " $ cLogin
        cLogin := AllTrim(cValToChar(RetCodUsr()))
    EndIf

Return cLogin

/*=================================================================
Funcao: CVRecUsrDsp
Info: Nome completo para tela. Usa o cadastro PSW (PswRet), nao UsrFullName.
Fernando Pessoa - TecSistem - 28/10/2026
*==================================================================*/
Static Function CVRecUsrDsp(cUsr)
    Local cRet As Character
    Local cNome As Character

    cRet := AllTrim(cValToChar(cUsr))
    cNome := ""

    If Empty(cRet)
        Return ""
    EndIf
    If " " $ cRet
        Return cRet
    EndIf

    If Upper(cRet) == Upper(AllTrim(cValToChar(RetCodUsr()))) .Or. ;
            Upper(cRet) == Upper(AllTrim(UsrRetName(RetCodUsr())))
        cNome := CVRecPswNm(RetCodUsr(), 1)
        If !Empty(cNome)
            Return cNome
        EndIf
    EndIf

    cNome := CVRecPswNm(cRet, 1)
    If !Empty(cNome)
        Return cNome
    EndIf

    cNome := CVRecPswNm(cRet, 2)
    If !Empty(cNome)
        Return cNome
    EndIf

Return cRet

/*=================================================================
Funcao: CVRecPswNm
Info: Nome completo no cadastro de usuarios (PswRet posicao 4).
Fernando Pessoa - TecSistem - 28/10/2026
*==================================================================*/
Static Function CVRecPswNm(cKey, nOrd)
    Local cNome As Character
    Local cCand As Character
    Local aUsr As Array
    Local nSav As Numeric
    Local nJ As Numeric

    Default nOrd := 1

    cNome := ""
    cCand := ""
    aUsr := {}
    nSav := 0
    nJ := 0

    If Empty(AllTrim(cValToChar(cKey)))
        Return ""
    EndIf

    BEGIN SEQUENCE
        nSav := PswOrder()
        PswOrder(nOrd)
        If PswSeek(AllTrim(cValToChar(cKey)), .T.)
            aUsr := PswRet(1)
        EndIf
    END SEQUENCE

    If nSav > 0
        BEGIN SEQUENCE
            PswOrder(nSav)
        END SEQUENCE
    EndIf

    If ValType(aUsr) != "A" .Or. Len(aUsr) == 0
        Return ""
    EndIf
    If ValType(aUsr[1]) == "A"
        aUsr := aUsr[1]
    EndIf
    If ValType(aUsr) != "A"
        Return ""
    EndIf

    If Len(aUsr) >= 4
        cNome := AllTrim(cValToChar(aUsr[4]))
    EndIf
    If Empty(cNome) .Or. !(" " $ cNome)
        For nJ := 1 To Len(aUsr)
            If ValType(aUsr[nJ]) != "C"
                Loop
            EndIf
            cCand := AllTrim(aUsr[nJ])
            If " " $ cCand
                cNome := cCand
                Exit
            EndIf
        Next nJ
    EndIf

    If Upper(cNome) == Upper(AllTrim(cValToChar(cKey)))
        cNome := ""
    EndIf

Return cNome

/*=================================================================
Funcao: CVRecGrvRF
Info: Grava DA_XUSRRF em todas as linhas ao encerrar o processo.
Fernando Pessoa - TecSistem - 26/10/2026
*==================================================================*/
Static Function CVRecGrvRF(aRecnos)
    Local aArea  := GetArea()
    Local cNome  := CVRecUsrNom()
    Local nTam   := 40
    Local nI     := 0
    Local nRec   := 0

    If ValType(aRecnos) != "A" .Or. Len(aRecnos) == 0
        Return Nil
    EndIf
    If !CVRecExiste("DA_XUSRRF")
        Return Nil
    EndIf

    DbSelectArea("SDA")
    nTam := Len(SDA->DA_XUSRRF)
    If nTam <= 0
        nTam := 40
    EndIf

    For nI := 1 To Len(aRecnos)
        nRec := aRecnos[nI]
        If ValType(nRec) != "N"
            nRec := Val(cValToChar(nRec))
        EndIf
        If nRec > 0
            SDA->(DbGoTo(nRec))
            If SDA->(Recno()) == nRec .And. !SDA->(Eof())
                RecLock("SDA", .F.)
                SDA->DA_XUSRRF := PadR(cNome, nTam)
                SDA->(MsUnlock())
            EndIf
        EndIf
    Next nI

    RestArea(aArea)
Return Nil

/*=================================================================
Funcao: CVRecCopiaArq
Info: Copia cOrigem pra cDestino 
*==================================================================*/
Static Function CVRecCopiaArq(cOrigem, cDestino)
    Local nOrig As Numeric
    Local nDest As Numeric
    Local nLido As Numeric
    Local cBuf As Character
    Local lOk As Logical

    nOrig := -1
    nDest := -1
    nLido := 0
    cBuf  := ""
    lOk   := .F.

    // Fernando Pessoa - TecSistem - 21/10/2026
    // Copia por bloco. MemoRead corta em 64 KB; __CopyFile e interno.
    If !File(cOrigem)
        Return .F.
    EndIf

    nOrig := FOpen(cOrigem, 0)
    If nOrig < 0
        Return .F.
    EndIf

    nDest := FCreate(cDestino)
    If nDest < 0
        FClose(nOrig)
        Return .F.
    EndIf

    cBuf := Space(4096)
    nLido := FRead(nOrig, @cBuf, 4096)
    While nLido > 0
        FWrite(nDest, SubStr(cBuf, 1, nLido), nLido)
        cBuf := Space(4096)
        nLido := FRead(nOrig, @cBuf, 4096)
    EndDo

    FClose(nOrig)
    FClose(nDest)
    lOk := File(cDestino)
Return lOk

/*=================================================================
Funcao: CVRecRelatorio
Info: Gera planilha 
*==================================================================*/
Static Function CVRecRelatorio(aHeader, aCols, cProc)
    Local oExcel    := FWMSEXCEL():New()
    Local cNomeArq  := "ConferenciaRecebimento_" + DTOS(Date()) + StrTran(Time(), ":", "") + ".xml"
    Local cArqWeb   := GetTempPath() + cNomeArq
    Local cArqSpool := "\spool\" + cNomeArq
    // Fernando Pessoa - TecSistem - 21/10/2026 - titulo da tabela com o processo
    Local cTabela   := "Processo: " + AllTrim(cValToChar(cProc))
    Local aLinha    := {}
    Local nI, nJ

    oExcel:AddworkSheet("Itens")
    oExcel:AddTable("Itens", cTabela)
    For nI := 1 To Len(aHeader)
        oExcel:AddColumn("Itens", cTabela, aHeader[nI][1], 1, 1)
    Next nI

    For nI := 1 To Len(aCols)
        aSize(aLinha, 0)
        For nJ := 1 To Len(aHeader)
            If aHeader[nJ][2] == "DA_XCONF"
                // Fernando Pessoa - TecSistem - 21/10/2026 - Conferido como S/N
                aAdd(aLinha, Iif(CVRecEhConferido(aCols[nI, nJ]), "S", "N"))
            Else
                aAdd(aLinha, AllTrim(cValToChar(aCols[nI, nJ])))
            EndIf
        Next nJ
        oExcel:AddRow("Itens", cTabela, AClone(aLinha))
    Next nI

    oExcel:Activate()
    oExcel:GetXMLFile(cArqWeb)

    If !CVRecCopiaArq(cArqWeb, cArqSpool)
        Return cArqWeb
    EndIf
Return cArqSpool

/*=================================================================
Funcao: CVRecEmailsSX5
Info: Busca destinatarios na SX5 
*==================================================================*/
Static Function CVRecEmailsSX5()
    Local cAlias  := GetNextAlias()
    Local cQuery  := ""
    Local cEmails := ""

    cQuery := " SELECT X5_DESCRI "
    cQuery += " FROM " + RetSqlName("SX5") + " SX5 "
    cQuery += " WHERE SX5.D_E_L_E_T_ = ' ' "
    cQuery += "   AND SX5.X5_TABELA = 'XL' "
    cQuery += "   AND SX5.X5_DESCRI <> ' ' "
    cQuery += " ORDER BY SX5.X5_CHAVE "

    DbUseArea(.T., "TOPCONN", TCGenQry(,,cQuery), cAlias, .F., .T.)

    While !(cAlias)->(EOF())
        If !Empty(cEmails)
            cEmails += ","
        EndIf
        cEmails += AllTrim((cAlias)->X5_DESCRI)

        (cAlias)->(DbSkip())
    End
    (cAlias)->(DbCloseArea())
Return cEmails

/*=================================================================
Funcao: CVRecEnviaMail
Info: Monta assunto/corpo e dispara o envio
*==================================================================*/
/*=================================================================
Funcao: CVRecAssunto
Info: Assunto com acento no formato MIME UTF-8 Base64.
Fernando Pessoa - TecSistem - 21/10/2026
*==================================================================*/
Static Function CVRecAssunto(cProc)
    Local cTxt := ""
    Local cB64 := ""

    // "Importa??o" e "conclu?do" em UTF-8 (fonte permanece ASCII)
    cTxt := "[Importa" + Chr(195) + Chr(167) + Chr(195) + Chr(163) + "o] Recebimento " + ;
            AllTrim(cValToChar(cProc)) + " conclu" + Chr(195) + Chr(173) + "do"

    If FindFunction("Encode64")
        cB64 := Encode64(cTxt)
    Else
        cB64 := CVRecB64(cTxt)
    EndIf

    cB64 := StrTran(cB64, CRLF, "")
    cB64 := StrTran(cB64, Chr(10), "")
    cB64 := StrTran(cB64, Chr(13), "")
    cB64 := StrTran(cB64, " ", "")
Return "=?UTF-8?B?" + cB64 + "?="

/*=================================================================
Funcao: CVRecB64
Info: Base64 local, se Encode64 nao existir no ambiente.
Fernando Pessoa - TecSistem - 21/10/2026
*==================================================================*/
Static Function CVRecB64(cTxt)
    Local cTab := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    Local cRet := ""
    Local nI, nLen, nA, nB, nC, nN

    nLen := Len(cTxt)
    nI := 1
    While nI <= nLen
        nA := Asc(SubStr(cTxt, nI, 1))
        nB := Iif(nI + 1 <= nLen, Asc(SubStr(cTxt, nI + 1, 1)), 0)
        nC := Iif(nI + 2 <= nLen, Asc(SubStr(cTxt, nI + 2, 1)), 0)
        nN := (nA * 65536) + (nB * 256) + nC
        cRet += SubStr(cTab, Int(nN / 262144) + 1, 1)
        cRet += SubStr(cTab, Int(Mod(nN, 262144) / 4096) + 1, 1)
        If nI + 1 <= nLen
            cRet += SubStr(cTab, Int(Mod(nN, 4096) / 64) + 1, 1)
        Else
            cRet += "="
        EndIf
        If nI + 2 <= nLen
            cRet += SubStr(cTab, Mod(nN, 64) + 1, 1)
        Else
            cRet += "="
        EndIf
        nI += 3
    EndDo
Return cRet

/*=================================================================
Funcao: CVRecOcorrenc
Info: Pergunta e grava DA_XOBSP na primeira linha do processo.
Fernando Pessoa - TecSistem - 21/10/2026
*==================================================================*/
Static Function CVRecOcorrenc(aRecnos, aHeader, aCols)
    Local nRecno := CVRec1Rec(aRecnos, aHeader, aCols)
    Local cObs   := Space(250)
    Local oDlg, oGet, oBtnOk, oBtnCan
    Local lOk    := .F.

    If nRecno <= 0
        Return Nil
    EndIf

    If !CVRecExiste("DA_XOBSP")
        MsgAlert("O campo DA_XOBSP nao existe neste ambiente. A ocorrencia do processo nao sera gravada.", "Atencao")
        Return Nil
    EndIf

    If !MsgYesNo("ATENCAO: Quer registrar alguma ocorrencia para este processo?", "Conferencia de Recebimento")
        Return Nil
    EndIf

    cObs := PadR(CVRecGetObs(nRecno), 250)

    DEFINE MSDIALOG oDlg TITLE "Ocorrencia do processo" FROM 000, 000 TO 160, 520 PIXEL
    @ 012, 010 SAY "Informe a ocorrencia (ate 250 caracteres):" SIZE 250, 010 OF oDlg PIXEL
    @ 028, 010 MSGET oGet VAR cObs SIZE 240, 012 OF oDlg PIXEL PICTURE "@!S70"
    @ 055, 140 BUTTON oBtnOk  PROMPT "Confirmar" SIZE 050, 014 OF oDlg PIXEL ACTION (lOk := .T., oDlg:End())
    @ 055, 195 BUTTON oBtnCan PROMPT "Cancelar"  SIZE 050, 014 OF oDlg PIXEL ACTION (lOk := .F., oDlg:End())
    ACTIVATE MSDIALOG oDlg CENTERED

    If lOk
        CVRecWrtObs(nRecno, AllTrim(cObs))
    EndIf
Return Nil

/*=================================================================
Funcao: CVRec1Rec
Info: Recno da primeira linha (menor Item NF).
Fernando Pessoa - TecSistem - 21/10/2026
*==================================================================*/
Static Function CVRec1Rec(aRecnos, aHeader, aCols)
    Local nRecno := 0
    Local nPosIt := 0
    Local nI, cItem, cMenor

    If ValType(aRecnos) != "A" .Or. Len(aRecnos) == 0
        Return 0
    EndIf

    nRecno := aRecnos[1]
    If ValType(aHeader) == "A" .And. ValType(aCols) == "A"
        nPosIt := AScan(aHeader, {|x| x[2] == "D1_ITEM"})
    EndIf

    If nPosIt > 0
        cMenor := ""
        For nI := 1 To Len(aCols)
            If nI > Len(aRecnos)
                Exit
            EndIf
            cItem := AllTrim(cValToChar(aCols[nI, nPosIt]))
            If Empty(cMenor) .Or. cItem < cMenor
                cMenor := cItem
                nRecno := aRecnos[nI]
            EndIf
        Next nI
    EndIf
Return nRecno

/*=================================================================
Funcao: CVRecGetObs
*==================================================================*/
Static Function CVRecGetObs(nRecno)
    Local cObs  := ""
    Local aArea := GetArea()

    If nRecno > 0 .And. CVRecExiste("DA_XOBSP")
        DbSelectArea("SDA")
        SDA->(DbGoTo(nRecno))
        cObs := AllTrim(cValToChar(SDA->DA_XOBSP))
    EndIf

    RestArea(aArea)
Return cObs

/*=================================================================
Funcao: CVRecWrtObs
*==================================================================*/
Static Function CVRecWrtObs(nRecno, cObs)
    Local aArea := GetArea()
    Local nTam  := 250

    If nRecno > 0 .And. CVRecExiste("DA_XOBSP")
        nTam := TamSX3("DA_XOBSP")[1]
        If nTam <= 0
            nTam := 250
        EndIf
        DbSelectArea("SDA")
        SDA->(DbGoTo(nRecno))
        RecLock("SDA", .F.)
        // Fernando Pessoa - TecSistem - 23/10/2026
        SDA->DA_XOBSP := PadR(Upper(AllTrim(cObs)), nTam)
        MsUnlock()
    EndIf

    RestArea(aArea)
Return Nil

/*=================================================================
Funcao: CVRecHtmlTxt
Info: Escapa texto livre para o corpo HTML do e-mail.
Fernando Pessoa - TecSistem - 21/10/2026
*==================================================================*/
Static Function CVRecHtmlTxt(cTxt)
    Local cRet := AllTrim(cValToChar(cTxt))

    cRet := StrTran(cRet, "&", "&amp;")
    cRet := StrTran(cRet, "<", "&lt;")
    cRet := StrTran(cRet, ">", "&gt;")
Return cRet

/*=================================================================
Funcao: CVRecQbr70
Info: Quebra texto em linhas de ate 70 caracteres (HTML com <br>).
Fernando Pessoa - TecSistem - 26/10/2026
*==================================================================*/
Static Function CVRecQbr70(cTxt)
    Local cRet  := ""
    Local cLin  := ""
    Local nPos  := 0
    Local nEsp  := 0
    Local aLin  := {}
    Local nI    := 0

    cTxt := AllTrim(cValToChar(cTxt))
    If Empty(cTxt)
        Return ""
    EndIf

    While !Empty(cTxt)
        If Len(cTxt) <= 70
            aAdd(aLin, cTxt)
            Exit
        EndIf
        nPos := 70
        nEsp := RAt(" ", Left(cTxt, 70))
        If nEsp >= 40
            nPos := nEsp
        EndIf
        aAdd(aLin, AllTrim(Left(cTxt, nPos)))
        cTxt := AllTrim(SubStr(cTxt, nPos + 1))
    EndDo

    For nI := 1 To Len(aLin)
        cLin := CVRecHtmlTxt(aLin[nI])
        If Empty(cRet)
            cRet := cLin
        Else
            cRet += "<br>" + cLin
        EndIf
    Next nI
Return cRet

Static Function CVRecEnviaMail(aCab, aHeader, aCols, aRecnos)
    Local cEmail    := CVRecEmailsSX5()
    Local cProc     := AllTrim(cValToChar(aCab[4]))
    Local cNomeForn := AllTrim(Posicione("SA2", 1, xFilial("SA2") + aCab[5] + aCab[6], "A2_NOME"))
    Local cUserRec  := AllTrim(UsrFullName(RetCodUsr()))
    Local cObsProc  := ""
    Local cObsLinha := ""
    // Fernando Pessoa - TecSistem - 21/10/2026
    // Assunto MIME UTF-8 (RFC 2047). Sem isso o Outlook mostra losango.
    Local cAssunto  := CVRecAssunto(cProc)
    Local cCorpo    := ""
    Local cArquivo  := ""

    cObsProc := AllTrim(CVRecGetObs(CVRec1Rec(aRecnos, aHeader, aCols)))
    If Empty(cObsProc)
        cObsLinha := "Observa&ccedil;&atilde;o geral do processo: nenhuma ocorr&ecirc;ncia"
    Else
        // Fernando Pessoa - TecSistem - 26/10/2026
        // Observacao em ate 70 caracteres por linha no corpo do e-mail.
        cObsLinha := "Observa&ccedil;&atilde;o geral do processo:<br>" + CVRecQbr70(cObsProc)
    EndIf

    cCorpo := "Recebimento conclu&iacute;do:<br><br>" + ;
              "- Processo: " + cProc + "<br>" + ;
              "- Fornecedor: " + aCab[5] + "/" + aCab[6] + " - " + cNomeForn + "<br>" + ;
              "- Usu&aacute;rio Inclus&atilde;o: " + aCab[7] + "<br>" + ;
              "- Usu&aacute;rio Recebimento: " + cUserRec + "<br>" + ;
              "- " + cObsLinha

    If Empty(cEmail)
        MsgAlert("Nao ha destinatarios configurados na SX5 (X5_TABELA = 'XL').", "Atencao")
        Return
    EndIf

    cArquivo := CVRecRelatorio(aHeader, aCols, cProc)

    CVRecXEnvMail(cArquivo, cEmail, cAssunto, cCorpo)
Return

/*=================================================================
Funcao: CVRecXEnvMail
Info: Envio via TMailManager/TMailMessage
*==================================================================*/
Static Function CVRecXEnvMail(cArquivo, cEmail, cAssunto, cCorpo)
    Local cAssuntoFinal := If(Empty(cAssunto), "Relatorio", cAssunto)
    Local cBodyFinal    := If(Empty(cCorpo), "Segue em anexo relatorio.", cCorpo)
    Local lMailAuth := GetMV("MV_RELAUTH",.F.,.T.)
    Local nPortSMTP := 587
    Local nTimeout  := GetMV("MV_RELTIME")
    Local xRet
    Local oServer
    Local oMessage

    Private cMailConta  := AllTrim(GetMV("MV_RELACNT"))
    Private cMailServer := AllTrim(GetMV("MV_RELSERV"))
    Private cMailSenha  := AllTrim(GetMV("MV_RELPSW"))
    Private nPosPort    := AT(":", cMailServer)

    If nPosPort > 0
        nPortSMTP   := Val(SubStr(cMailServer, nPosPort + 1))
        cMailServer := AllTrim(SubStr(cMailServer, 1, nPosPort - 1))
    EndIf

    If Empty(cArquivo) .Or. Empty(cEmail)
        Return .F.
    EndIf

    oServer := TMailManager():New()
    oServer:SetUseTLS(.T.)
    oServer:SetUseSSL(.T.)

    xRet := oServer:Init("", cMailServer, AllTrim(GetMV("MV_RELFROM",.F.,"no-reply@carvalhaes.net")), cMailSenha,, nPortSMTP)

    If xRet <> 0
        MsgAlert("O servidor SMTP nao foi inicializado: " + oServer:GetErrorString(xRet))
        Return .F.
    EndIf

    xRet := oServer:SetSMTPTimeout(nTimeout)

    If xRet <> 0
        MsgAlert("Tempo limite para " + cValToChar(nTimeout))
    EndIf

    xRet := oServer:SMTPConnect()

    If xRet <> 0
        MsgAlert("Nao foi possivel conectar ao server SMTP: " + oServer:GetErrorString(xRet))
        Return .F.
    EndIf

    If lMailAuth
        xRet := oServer:SmtpAuth(cMailConta, cMailSenha)

        If xRet <> 0
            MsgAlert("Nao foi possivel autenticar no server SMTP: " + oServer:GetErrorString(xRet))
            oServer:SMTPDisconnect()
            Return .F.
        EndIf
    EndIf

    oMessage := TMailMessage():New()
    oMessage:Clear()

    oMessage:cDate    := cValToChar(Date())
    oMessage:cFrom    := AllTrim(GetMV("MV_RELFROM",.F.,"no-reply@carvalhaes.net"))
    oMessage:cTo      := cEmail
    oMessage:cSubject := cAssuntoFinal
    oMessage:cBody    := cBodyFinal

    xRet := oMessage:AttachFile(cArquivo)

    If xRet < 0
        MsgAlert("Nao foi possivel anexar o arquivo: " + cArquivo)
    EndIf

    xRet := oMessage:Send(oServer)

    If xRet <> 0
        MsgAlert("Nao foi possivel enviar o relatorio: " + oServer:GetErrorString(xRet))
    EndIf

    xRet := oServer:SMTPDisconnect()
Return .T.
