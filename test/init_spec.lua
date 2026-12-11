local t = require "test.testutil"
local h = require "test.helpers"
h.configure()
local toggle = require "test-toggle"

local function has_error(fn, expected)
    t.matches(expected, t.pcall_err(fn), true)
end

t.describe("test-toggle resolution", function()
    t.after_each(function()
        toggle.setup { filetypes = {} }
    end)

    t.it("registers template and callback rules", function()
        toggle.register("custom", {
            { detect = "([^/]+)%.impl$", template = "%1.spec" },
            {
                detect = "([^/]+)%.spec$",
                transform = function(path)
                    return path:gsub("%.spec$", ".impl")
                end,
            },
        })
        local root = h.work "custom"
        t.eq(
            vim.fs.joinpath(root, "name.spec"),
            toggle.resolve(vim.fs.joinpath(root, "name.impl"), "custom")
        )
        t.eq(
            vim.fs.joinpath(root, "name.impl"),
            toggle.resolve(vim.fs.joinpath(root, "name.spec"), "custom")
        )
    end)

    t.it(
        "returns descriptive errors for unmatched and unnamed paths",
        function()
            local target, err = toggle.resolve(h.work "README.md", "go")
            t.eq(nil, target)
            t.matches("no matching rule", err, true)

            target, err = toggle.resolve("", "go")
            t.eq(nil, target)
            t.eq("current buffer has no file name", err)
        end
    )

    t.it("reports unknown presets and invalid transformations", function()
        local target, err = toggle.resolve(h.work "name.go", "missing")
        t.eq(nil, target)
        t.matches("unknown preset", err, true)

        target, err = toggle.resolve(h.work "name.go", {
            {
                detect = "%.go$",
                transform = function()
                    error "failed"
                end,
            },
        })
        t.eq(nil, target)
        t.matches("transform failed", err, true)

        target, err = toggle.resolve(h.work "name.go", {
            {
                detect = "%.go$",
                transform = function(path)
                    return path
                end,
            },
        })
        t.eq(nil, target)
        t.matches("did not change", err, true)
    end)

    t.it("validates preset and rule schemas", function()
        has_error(function()
            toggle.register("", {})
        end, "preset name")
        has_error(function()
            toggle.register("empty", {})
        end, "non-empty list")
        has_error(function()
            toggle.register("broken", {
                {
                    detect = "%.go$",
                    template = ".test.go",
                    transform = function() end,
                },
            })
        end, "exactly one")
    end)

    t.it("validates setup configuration", function()
        has_error(function()
            toggle.setup { command = "" }
        end, "command must be")
        has_error(function()
            toggle.setup { keymap = true }
        end, "keymap must be")
        has_error(function()
            toggle.setup { filetypes = {} }
            toggle.setup {
                filetypes = {
                    go = { preset = "go", rules = {} },
                },
            }
        end, "mutually exclusive")
        has_error(function()
            toggle.setup {
                filetypes = {
                    go = { preset = "missing" },
                },
            }
        end, "unknown preset")
    end)
end)
