-- Minimal Java LSP support for navigation in Maven/Gradle projects.
-- The JDK and JDTLS executable are provided by the Nix Home Manager profile.
return {
  {
    'mfussenegger/nvim-jdtls',
    ft = 'java',
    config = function()
      local root_dir = require('jdtls.setup').find_root {
        'pom.xml',
        'mvnw',
        'build.gradle',
        'build.gradle.kts',
        'gradlew',
        '.git',
      }

      if not root_dir then
        return
      end

      local workspace_dir = vim.fn.stdpath 'cache' .. '/jdtls/' .. vim.fn.sha256(root_dir):sub(1, 16)
      require('jdtls').start_or_attach {
        cmd = { 'jdtls', '-data', workspace_dir },
        root_dir = root_dir,
      }
    end,
  },
}
