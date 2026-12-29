#INCLUDE "TOTVS.CH"

/*/{Protheus.doc} A261LINOK
Substitui o LinhaOK da MATA261: linha sem endereco destino nao e criticada
(SALDOLOCLZ). A gravacao continua no A261TOK, que descarta essas linhas.
@author Fernando Pessoa - TecSistem
@since 30/10/2026
@return logical, .T. se a linha pode ser abandonada
/*/
User Function A261LINOK()
Return U_MT261LnOk()
