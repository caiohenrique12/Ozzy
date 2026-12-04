.PHONY: help install-personal sync check install-hooks

OZZY_ROOT := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
SKILLS_SRC := $(OZZY_ROOT)/.cursor/skills
AGENTS_SRC := $(OZZY_ROOT)/.cursor/agents
PERSONAL_SKILLS := $(HOME)/.cursor/skills
PERSONAL_AGENTS := $(HOME)/.cursor/agents

help:
	@echo "ozzy — shared Cursor skills + subagents"
	@echo ""
	@echo "  make install-personal     Symlink skills (+ _reference) to ~/.cursor/skills/ and agents to ~/.cursor/agents/"
	@echo "  make sync PROJECT=path    Install skills + agents into PROJECT/.cursor/"
	@echo "  make sync PROJECT=path LINK=1   Use symlinks instead of rsync copy"
	@echo "  make install-hooks PROJECT=path Copy the ozzy-guard hook into PROJECT/.cursor/"
	@echo "  make check                Validate SKILL.md / agent frontmatter and relative links"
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

sync: check
	@test -n "$(PROJECT)" || (echo "Usage: make sync PROJECT=/path/to/rails-app [LINK=1]" && exit 1)
	@$(OZZY_ROOT)/scripts/sync-to-project.sh "$(PROJECT)" $(if $(LINK),--link,)

install-hooks:
	@test -n "$(PROJECT)" || (echo "Usage: make install-hooks PROJECT=/path/to/rails-app" && exit 1)
	@mkdir -p "$(PROJECT)/.cursor/hooks"
	@cp -f "$(OZZY_ROOT)/hooks/ozzy-guard.sh" "$(PROJECT)/.cursor/hooks/ozzy-guard.sh"
	@chmod +x "$(PROJECT)/.cursor/hooks/ozzy-guard.sh"
	@if [ -f "$(PROJECT)/.cursor/hooks.json" ]; then \
		echo "$(PROJECT)/.cursor/hooks.json exists — merge hooks/hooks.json.example by hand"; \
	else \
		cp "$(OZZY_ROOT)/hooks/hooks.json.example" "$(PROJECT)/.cursor/hooks.json"; \
		echo "created $(PROJECT)/.cursor/hooks.json"; \
	fi

check:
	@bash $(OZZY_ROOT)/scripts/check-skills.sh
