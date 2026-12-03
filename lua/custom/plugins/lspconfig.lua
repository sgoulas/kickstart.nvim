-- LSP Configuration with Mason
return {
    'neovim/nvim-lspconfig',
    dependencies = {
        { 'mason-org/mason.nvim', opts = {} },
        'mason-org/mason-lspconfig.nvim',
        'WhoIsSethDaniel/mason-tool-installer.nvim',
        { 'j-hui/fidget.nvim',    opts = {} },
        'saghen/blink.cmp',
    },
    config = function()
        vim.api.nvim_create_autocmd('LspAttach', {
            group = vim.api.nvim_create_augroup('kickstart-lsp-attach', { clear = true }),
            callback = function(event)
                local map = function(keys, func, desc, mode)
                    mode = mode or 'n'
                    vim.keymap.set(mode, keys, func, { buffer = event.buf, desc = 'LSP: ' .. desc })
                end

                -- grn (rename) and gra (code action) are built-in defaults in Neovim 0.12
                map('grr', function()
                    require('telescope.builtin').lsp_references({
                        file_ignore_patterns = { '%.test%.', '%.spec%.', '_test%.', '_spec%.' },
                    })
                end, '[G]oto [R]eferences (no tests)')
                map('grR', require('telescope.builtin').lsp_references, '[G]oto [R]eferences (all)')
                map('gri', require('telescope.builtin').lsp_implementations, '[G]oto [I]mplementation')
                map('grd', vim.lsp.buf.definition, '[G]oto [D]efinition')
                map('grD', vim.lsp.buf.declaration, '[G]oto [D]eclaration')
                map('gs', require('telescope.builtin').lsp_document_symbols, 'Open Document Symbols')
                map('gS', require('telescope.builtin').lsp_dynamic_workspace_symbols, 'Open Workspace Symbols')

                -- Open definition in a new tab
                map('<leader>gt', function()
                    vim.cmd 'tab split'
                    vim.lsp.buf.definition()
                end, '[G]oto Definition in New [T]ab')

                local client = vim.lsp.get_client_by_id(event.data.client_id)
                if client and client:supports_method(vim.lsp.protocol.Methods.textDocument_documentHighlight, event.buf) then
                    local highlight_augroup = vim.api.nvim_create_augroup('kickstart-lsp-highlight', { clear = false })
                    vim.api.nvim_create_autocmd({ 'CursorHold', 'CursorHoldI' }, {
                        buffer = event.buf,
                        group = highlight_augroup,
                        callback = vim.lsp.buf.document_highlight,
                    })

                    vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI' }, {
                        buffer = event.buf,
                        group = highlight_augroup,
                        callback = vim.lsp.buf.clear_references,
                    })

                    vim.api.nvim_create_autocmd('LspDetach', {
                        group = vim.api.nvim_create_augroup('kickstart-lsp-detach', { clear = true }),
                        callback = function(event2)
                            vim.lsp.buf.clear_references()
                            vim.api.nvim_clear_autocmds { group = 'kickstart-lsp-highlight', buffer = event2.buf }
                        end,
                    })
                end

                -- Toggle inlay hints
                if client and client:supports_method(vim.lsp.protocol.Methods.textDocument_inlayHint, event.buf) then
                    map('<leader>th', function()
                        vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled { bufnr = event.buf })
                    end, '[T]oggle Inlay [H]ints')
                end
            end,
        })

        -- Diagnostic Config
        vim.diagnostic.config {
            severity_sort = true,
            float = { border = 'rounded', source = 'if_many' },
            underline = { severity = vim.diagnostic.severity.ERROR },
            signs = vim.g.have_nerd_font and {
                text = {
                    [vim.diagnostic.severity.ERROR] = '󰅚 ',
                    [vim.diagnostic.severity.WARN] = '󰀪 ',
                    [vim.diagnostic.severity.INFO] = '󰋽 ',
                    [vim.diagnostic.severity.HINT] = '󰌶 ',
                },
            } or {},
            virtual_text = {
                source = 'if_many',
                spacing = 2,
                format = function(diagnostic)
                    return diagnostic.message
                end,
            },
        }

        local capabilities = require('blink.cmp').get_lsp_capabilities()

        local servers = {
            pyright = {},
            cssls = {},
            somesass_ls = {},
            oxlint = {},
            tsc = {
                filetypes = {
                    'javascript',
                    'javascriptreact',
                    'javascript.jsx',
                    'typescript',
                    'typescriptreact',
                    'typescript.tsx',
                    'mjs',
                },
                settings = {
                    ['js/ts'] = {
                        inlayHints = {
                            enumMemberValues = { enabled = true },
                            functionLikeReturnTypes = { enabled = false },
                            parameterNames = {
                                enabled = 'literals',
                                suppressWhenArgumentMatchesName = true,
                            },
                            parameterTypes = { enabled = true },
                            propertyDeclarationTypes = { enabled = true },
                            variableTypes = { enabled = false },
                        },
                    },
                },
            },
            lua_ls = {
                settings = {
                    Lua = {
                        completion = {
                            callSnippet = 'Replace',
                        },
                    },
                },
            },
        }

        --[[
        Fix specific to the webapp project and its structure. In that repo,
        packages/lib/tsconfig.json includes only packages/lib/src, so the tsc
        server does not load the apps/baseline project when you open a
        packages file. Find references then misses the usages in apps/baseline.
        This opens one app file in a hidden buffer to load that project.
        Removing this fix means fixing the project layout in the webapp itself.
        --]]
        vim.api.nvim_create_autocmd('LspAttach', {
            group = vim.api.nvim_create_augroup('webapp-load-app-project', { clear = true }),
            callback = function(event)
                local client = vim.lsp.get_client_by_id(event.data.client_id)
                if not client or client.name ~= 'tsc' then
                    return
                end

                local anchor = client.root_dir .. '/apps/baseline/sentry.edge.config.ts'
                if vim.fn.filereadable(anchor) == 0 then
                    return
                end

                local buf = vim.fn.bufadd(anchor)
                vim.fn.bufload(buf)
                vim.bo[buf].filetype = 'typescript'
                vim.lsp.buf_attach_client(buf, client.id)
            end,
        })

        -- Register mjs filetype
        vim.filetype.add({
            extension = {
                mjs = 'javascript',
            },
        })

        local ensure_installed = vim.tbl_keys(servers or {})
        vim.list_extend(ensure_installed, {
            'stylua',
            'oxfmt',
            'prettier',
        })
        require('mason-tool-installer').setup { ensure_installed = ensure_installed }

        require('mason-lspconfig').setup {
            ensure_installed = {},
            automatic_installation = false,
            automatic_enable = false,
        }

        for server_name, server in pairs(servers) do
            server.capabilities = vim.tbl_deep_extend('force', {}, capabilities, server.capabilities or {})

            if vim.lsp.config and vim.lsp.enable then
                vim.lsp.config(server_name, server)
                vim.lsp.enable(server_name)
            else
                require('lspconfig')[server_name].setup(server)
            end
        end
    end,
}
