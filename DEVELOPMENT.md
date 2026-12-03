# Developing Renfield

You must install [SWI Prolog](https://www.swi-prolog.org/).

A nix flake is provided with a devshell (`nix develop`) containing SWI Prolog, `just`, and `vampire`.

### LSP server for development
To install a Prolog LSP server:
```
swipl pack install lsp_server
```
