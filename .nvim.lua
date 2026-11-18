vim.filetype.add({
	extension = {
		pl = "prolog",
	},
})

vim.lsp.enable("prolog_ls")

vim.cmd[[set runtimepath+=.nvim]]
