.PHONY: help install-personal sync upgrade check install-hooks test-hooks

OZZY_ROOT := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
SKILLS_SRC := $(OZZY_ROOT)/.cursor/skills
AGENTS_SRC := $(OZZY_ROOT)/.cursor/agents
PERSONAL_SKILLS := $(HOME)/.cursor/skills
PERSONAL_AGENTS := $(HOME)/.cursor/agents

help:
	@echo "ozzy — shared Cursor skills + subagents"
	@echo ""
	@echo "  make install-personal     Symlink skills (+ _reference) to ~/.cursor/skills/ and agents to ~/.cursor/agents/"
	@echo "  make sync PROJECT=path    Install skills + agents + ozzy-router.mdc into PROJECT/.cursor/"
	@echo "  make sync PROJECT=path LINK=1   Use symlinks instead of rsync copy"
	@echo "  make upgrade PROJECT=path Idempotent: sync skills/agents + install/merge hooks (incl. stop)"
	@echo "  make upgrade PROJECT=path LINK=1   Same, with symlinked skills/agents"
	@echo "  make install-hooks PROJECT=path Install/merge the ozzy hooks into PROJECT"
	@echo "  make test-hooks           Run the guard / stop / push-lock tests in a temp git repo"
	@echo "  make check                Validate SKILL.md / agent frontmatter, ozzy-router.mdc, and relative links"
	@echo ""
	@echo "To symlink into a single project (keeps other project agents):"
	@echo "  ./scripts/link-project-skills.sh /path/to/project"

install-personal: check
	@mkdir -p "$(PERSONAL_SKILLS)" "$(PERSONAL_AGENTS)"
	@for d in "$(SKILLS_SRC)"/*/; do \
		name=$$(basename "$$d"); \
		case "$$name" in _*) continue ;; esac; \
		test -f "$$d/SKILL.md" || continue; \
		ln -sfn "$$d" "$(PERSONAL_SKILLS)/$$name"; \
		echo "linked $$name -> $$d"; \
	done
	@# _reference has no SKILL.md (not a skill) but skills link to ../_reference/*.md
	@ln -sfn "$(SKILLS_SRC)/_reference" "$(PERSONAL_SKILLS)/_reference"
	@echo "linked _reference"
	@for f in "$(AGENTS_SRC)"/*.md; do \
		test -f "$$f" || continue; \
		ln -sfn "$$f" "$(PERSONAL_AGENTS)/$$(basename "$$f")"; \
		echo "linked agent $$(basename "$$f")"; \
	done
	@# Personal hooks: merge Ozzy entries into ~/.cursor/hooks.json and copy scripts
	@mkdir -p "$(HOME)/.cursor/hooks"
	@for f in ozzy-guard.sh ozzy-verify.sh ozzy-stop.sh ozzy-run-state.sh; do \
		cp -f "$(OZZY_ROOT)/hooks/$$f" "$(HOME)/.cursor/hooks/$$f"; \
		chmod +x "$(HOME)/.cursor/hooks/$$f"; \
		echo "installed ~/.cursor/hooks/$$f"; \
	done
	@# Personal hooks.json uses ./hooks/... paths (relative to ~/.cursor/)
	@tmp=$$(mktemp); \
	sed 's|\.cursor/hooks/|./hooks/|g' "$(OZZY_ROOT)/hooks/hooks.json.example" > "$$tmp"; \
	python3 "$(OZZY_ROOT)/scripts/merge-hooks-json.py" "$$tmp" "$(HOME)/.cursor/hooks.json"; \
	rm -f "$$tmp"

sync: check
	@test -n "$(PROJECT)" || (echo "Usage: make sync PROJECT=/path/to/project [LINK=1]" && exit 1)
	@$(OZZY_ROOT)/scripts/sync-to-project.sh "$(PROJECT)" $(if $(LINK),--link,)

# Idempotent upgrade path for existing projects: skills + agents + hooks (merged).
upgrade: check
	@test -n "$(PROJECT)" || (echo "Usage: make upgrade PROJECT=/path/to/project [LINK=1]" && exit 1)
	@$(OZZY_ROOT)/scripts/sync-to-project.sh "$(PROJECT)" $(if $(LINK),--link,)
	@$(OZZY_ROOT)/scripts/install-hooks.sh "$(PROJECT)"
	@echo "upgrade complete: $(PROJECT)"

install-hooks:
	@test -n "$(PROJECT)" || (echo "Usage: make install-hooks PROJECT=/path/to/project" && exit 1)
	@$(OZZY_ROOT)/scripts/install-hooks.sh "$(PROJECT)"

test-hooks:
	@bash $(OZZY_ROOT)/scripts/test-hooks.sh

check:
	@bash $(OZZY_ROOT)/scripts/check-skills.sh
