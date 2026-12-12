{
  description = "nixpkgs with the unfree bits enabled";

  inputs = {
      llm-agents.url = "github:numtide/llm-agents.nix";
      nixpkgs.follows = "llm-agents/nixpkgs";
      emacs-overlay.url = "github:nix-community/emacs-overlay/master";
  };

  outputs =
    { self, nixpkgs, emacs-overlay, llm-agents }:
    let
      # Support the same list of systems as upstream.
      systems = lib.systems.flakeExposed;

      hydraSystems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      lib = nixpkgs.lib;

      eachSystem = lib.genAttrs systems;
    in
    {
      # Inherit from upstream
      inherit (nixpkgs) lib nixosModules htmlDocs;

      # But replace legacyPackages with the unfree version
      legacyPackages = eachSystem (
        system:
        import nixpkgs {
          inherit system;
          config = {
            allowUnfree = true;
            allowUnsupportedSystem = true;
            allowBroken = true;
          };
          overlays = [ 
            emacs-overlay.overlays.default 
            llm-agents.overlays.shared-nixpkgs
          ];
        }
      );

      templates = {
        devShell = {
          description = "devshell with nixpkgs-unfree";
          path = ./templates/dev-shell;
        };
        default = {
          description = "flake with nixpkgs-unfree";
          path = ./templates/default;
        };
      };

      devShells = eachSystem (system: {
        default =
          with self.legacyPackages.${system};
          mkShell {
            packages = [
              jq
              nix-eval-jobs
            ];
          };
      });

      # And load all the unfree+redistributable packages as checks
      checks = eachSystem (system: import ./checks.nix { inherit nixpkgs system; });

      hydraJobs = {
        # Re-expose the flake checks as hydra jobs.
        checks = lib.genAttrs hydraSystems (system: self.checks.${system});
      };
    };
}
