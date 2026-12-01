# 🚀 Proxmox Infrastructure

Repozytorium zawierające definicję IaC dla środowiska Proxmox. Całość jest zarządzana przy użyciu GitHub Actions, a wdrożenia odbywają się automatycznie poprzez Pull Requesty.

> **Uwaga:** To repozytorium zarządza IaC środowiska. Logika modułów i ról jest przechowywana w zewnętrznych, wersjonowanych repozytoriach:
>
> - `terraform-modules`: https://github.com/skni-kod/terraform-modules
> - `ansible-roles`: https://github.com/skni-kod/ansible-roles

## 🔄 Proces Wdrażania Zmian

Wdrażanie zmian opiera się na tworzeniu Pull Requesta:

1. **Utworzenie brancha:** Stwórz nową gałąź z najnowszego `main` i wprowadź zmiany (np. zmodyfikuj istniejący komponent lub stwórz nowy).
2. **Otwarcie Pull Requesta:** Wypchnij gałąź na GitHuba i otwórz PR.
3. **Automatyczna Walidacja (CI):** Workflow `pr-plan.yml` uruchomi się automatycznie:
   - Zwaliduje kod Terraforma.
   - Sprawdzi składnię Ansible (`ansible-lint`).
   - Wygeneruje i wyświetli `terraform plan`.
4. **Akceptacja Wdrożenia:** Jeśli akceptujesz wygenerowany plan, dodaj w Pull Requeście komentarz o treści:
   ```text
   /apply
   ```
   **Proces wdrożenia (CD):** Workflow pr-apply.yml przechwyci komendę, wdroży infrastrukturę (terraform apply), skonfiguruje maszyny (ansible-playbook) i automatycznie zamknie (zmerguje) Pull Request.

## 🛠️ Architektura i Stack Technologiczny

- **Provisioning (Sprzęt):** Terraform (provider `bpg/proxmox`)
- **Konfiguracja (System/Aplikacje):** Ansible (z wtyczką dynamic inventory `community.proxmox`)
- **Zarządzanie Stanem (Backend):** MinIO
- **CI/CD:** GitHub Actions

## 📂 Struktura Repozytorium

Repozytorium jest podzielone na komponenty infrastruktury (np. `k8s-cluster`). Każdy komponent zawiera własną warstwę provisioningową (Terraform) oraz konfiguracyjną (Ansible).

```text
proxmox-infrastructure/
├── .github/
│   └── workflows/
│       ├── pr-plan.yml      # Walidacja, Linting i Terraform Plan
│       └── pr-apply.yml     # Wdrażanie infrastruktury
├── components/
│   └── k8s-cluster/
│       ├── ansible/
│       │   ├── inventory.proxmox.yml  # Dynamic inventory Proxmox
│       │   ├── playbook.yml           # Główny playbook Ansible
│       │   └── requirements.yml       # Zewnętrzne, wersjonowane role
│       └── terraform/
│           ├── main.tf                # Główny plik tf, Odwołania do zewnętrznych modułów
│           ├── variables.tf           # Deklaracja zmiennych
│           └── *.tfvars               # Konfiguracja unikalna dla komponentu (IP, zasoby, nazwy)
└── README.md
```

## ⚡ CI/CD workflows (GitHub Actions)

Infrastruktura jest zarządzana przez dwa główne workflowy:

### 1. Walidacja i Planning (`pr-plan.yml`)

**Trigger:** Utworzenie lub aktualizacja (push) w Pull Requeście.
Workflow dba o jakość kodu i bezpieczeństwo wdrożenia, nie wprowadzając jeszcze żadnych zmian w środowisku.

- **Wykrywanie zmian:** Sprawdza, które komponenty infrastruktury (np. folder `components/k8s-cluster`) zostały zmodyfikowane.
- **Linting i Walidacja:** Sprawdza formatowanie Terraforma (`terraform fmt/validate`) oraz jakość kodu Ansible (`ansible-lint`).
- **Planowanie (Terraform Plan):** Generuje podgląd zmian (plan) w infrastrukturze i prezentuje go, dając możliwość weryfikacji przed faktycznym wdrożeniem.

### 2. Wdrożenie (`pr-apply.yml`)

**Trigger:** Dodanie komentarza o treści `/apply` w otwartym Pull Requeście.
Workflow ten odpowiada za faktyczną realizację zmian w środowisku Proxmox i jest uruchamiany po zatwierdzeniu planu.

- **Provisioning (Terraform):** Wykonuje `terraform apply -auto-approve`, tworząc lub modyfikując sprzęt wirtualny na Proxmoxie.
- **Konfiguracja (Ansible):** Pobiera dynamic inventory nowo utworzonych maszyn z Proxmoxa i uruchamia `ansible-playbook`, konfigurując systemy operacyjne i aplikacje.
- **Finalizacja:** Po pomyślnym nałożeniu zmian, workflow automatycznie merguje gałąź do `main` i usuwa branch tymczasowy, zamykając PR.

## 🔐 Wymagane Sekrety (GitHub Secrets)

Aby środowisko CI/CD mogło poprawnie funkcjonować, w ustawieniach repozytorium (_Settings -> Secrets and variables -> Actions_) muszą być zdefiniowane następujące sekrety:

### 1. Dostęp do węzłów i repozytoriów

- **`SSH_PRIVATE_KEY`** - Klucz prywatny ed25519 używany przez Ansible do logowania na wdrażane maszyny oraz do pobierania prywatnych ról z GitHuba.

### 2. Backend Terraforma (MinIO S3)

- **`MINIO_ACCESS_KEY`** - Identyfikator dostępu do MinIO.
- **`MINIO_SECRET_KEY`** - Klucz do MinIO.

### 3. Autoryzacja Proxmox (Terraform & Ansible)

- **`PROXMOX_API_TOKEN`** - Pełny token API w formacie wymaganym przez Terraforma (np. `user@pve!token=uuid`).
- **`PROXMOX_TOKEN_ID`** - Pierwsza część tokenu (np. `user@pve!token`) wymagana przez wtyczkę Ansible.
- **`PROXMOX_TOKEN_SECRET`** - Druga część tokenu, czyli sam klucz (UUID) wymagany przez wtyczkę Ansible.

### 4. Odszyfrowywanie sekretów (SOPS + age)

- **`SOPS_AGE_KEY`** - Prywatny klucz age tożsamości `ci-runner`. Używany przez `sops` (poprzez `community.sops`) do odszyfrowania plików z katalogów `components/*/secrets/` w locie podczas playbooka. Klucz publiczny tej tożsamości jest dopisany do `.sops.yaml`.

## Opis części sprzętowej i konfiguracyjnej

<details>
<summary><b>🏗️ Część sprzętowa (Terraform)</b></summary>

Katalog `terraform/` wewnątrz każdego komponentu (np. `components/k8s-cluster/terraform/`) odpowiada za provisioning czystej infrastruktury wirtualnej w Proxmoxie (np. maszyny wirtualne czy kontenery).

Kluczowe elementy:

- **Zarządzanie Stanem w chmurze (MinIO / S3):**
  Plik `.tfstate` nigdy nie jest przetrzymywany w repozytorium (jest ignorowany przez Git). Zamiast tego, jest bezpiecznie przechowywany na serwerze MinIO. Zapewnia to bezpieczną pracę workflowów CI/CD i eliminuje ryzyko konfliktów przy jednoczesnych wdrożeniach.

- **Wykorzystanie modułów (`main.tf`):**
  Główny plik konfiguracyjny nie powiela niskopoziomowego kodu tworzenia maszyn. `main.tf` odwołuje się do zewnętrznych, wersjonowanych modułów (z repozytorium `terraform-modules`), przekazując do nich odpowiednie parametry. Dzięki temu logika tworzenia VM-ek, czy kontenerów jest ujednolicona.

- **Zmienne środowiskowe (`*.tfvars`):**
  Przechowuje jawne parametry wdrożenia, takie jak liczba węzłów (`count`), adresacja IP, wielkość dysków czy przydział pamięci.

- **Integracja z Ansible (Tagowanie maszyn):**
  Terraform nie tylko tworzy maszyny, ale również nadaje im odpowiednie metadane i tagi w Proxmoxie (np. `k8s-master`, `k8s-worker`). Na podstawie tych tagów wtyczka dynamic inventory Ansible wie, jakie role aplikacyjne przypisać do konkretnych maszyn tuż po ich uruchomieniu.

</details>

<details>
<summary><b>⚙️ Część konfiguracyjna (Ansible)</b></summary>

Katalog `ansible/` wewnątrz każdego komponentu (np. `components/k8s-cluster/ansible/`) odpowiada za post-provisioning. Podczas gdy Terraform dostarcza "czysty" sprzęt wirtualny, Ansible konfiguruje systemy operacyjne i instaluje aplikacje (m.in. przygotowanie środowiska).

Kluczowe elementy architektury konfiguracyjnej:

- **Dynamic Inventory (`inventory.proxmox.yml`):**
  Zamiast statycznej listy adresów IP, projekt korzysta z wtyczki `community.proxmox`. Ansible łączy się z API Proxmoxa i w locie pobiera listę uruchomionych maszyn wirtualnych. Grupowanie węzłów odbywa się na podstawie tagów lub nazw nadanych wcześniej przez Terraforma.

- **Zewnętrzne zależności (`requirements.yml`):**
  Repozytorium `proxmox-infrastructure` nie zawiera samej logiki konfiguracyjnej (tasków). Plik `requirements.yml` definiuje, z jakich zewnętrznych repozytoriów (`ansible-roles`) i w jakich **dokładnych wersjach** (tagach) pobrać konkretne role. Pozwala to na niezależny rozwój ról i bezpieczne, wersjonowane wdrożenia.

- **Wdrożenie ról (`playbook.yml`):**
  Główny punkt wejścia dla konfiguracji, który mapuje zaimportowane role do odpowiednich grup maszyn wykrytych w dynamic inventory

</details>

## 🔐 Zarządzanie sekretami (SOPS + age)

Sekrety aplikacji (pliki `.env`) są szyfrowane narzędziem [SOPS](https://github.com/getsops/sops) przy użyciu [age](https://github.com/FiloSottile/age). Każdy członek zespołu oraz każda maszyna mają **własną tożsamość age** (klucz publiczny + prywatny). Plik jest szyfrowany **na wszystkie klucze odbiorców naraz**, dzięki czemu:

- **Onboarding** – nowa osoba generuje klucz (`age-keygen`), wysyła Ci **wyłącznie klucz publiczny**, dopisujesz go do `.sops.yaml` i wykonujesz `sops updatekeys components/*/secrets/*.env`.
- **Offboarding** – usuwasz klucz z `.sops.yaml` i wykonujesz `sops updatekeys`. Osoba traci dostęp do nowych wersji plików. **Uwaga:** widziała już stare wartości, więc sekrety, do których miała dostęp, trzeba **zrotować**.
- **Maszyny** – `docker-stag` i `docker-prod` mają własne klucze age (można je wyprowadzić z klucza SSH hosta przez `ssh-to-age`). Zespół nie musi nic wgrywać ręcznie.
- **Wygoda** – `sops components/docker-prod/secrets/tailscale-authkey.env` otwiera plik w edytorze i szyfruje po zapisie. W `git diff` widać zmianę kluczy odbiorców, a same wartości pozostają zaszyfrowane.

### Struktura i rozdział środowisk

Każda aplikacja to katalog w `ansible/files/`, a jej zaszyfrowany `.env` leży **obok** `docker-compose.yml` w tym samym katalogu. Sekrety są rozdzielone per maszyna, z **różnymi listami odbiorców**:

```text
components/
├── docker-stag/
│   ├── ansible/files/
│   │   ├── tailscale/
│   │   │   ├── docker-compose.yml
│   │   │   └── .env                # zaszyfrowany (staging)
│   │   └── portainer/docker-compose.yml
│   └── terraform/
└── docker-prod/
    ├── ansible/files/
    │   └── portainer/docker-compose.yml
    └── terraform/
```

- `components/docker-stag/ansible/files/` odszyfruje tylko tożsamość `docker-stag` (i zespół), **nie** `docker-prod`.
- `components/docker-prod/ansible/files/` odszyfruje tylko tożsamość `docker-prod` (i zespół), **nie** `docker-stag`.

Playbook **sam wykrywa** aplikacje (katalogi z `docker-compose.yml`) i w razie obecności `.env` odszyfrowuje go do `/opt/docker-project/<app>/.env` (0600). Nowa aplikacja = nowy katalog + opcjonalny `.env`.

Zasady szyfrowania definiuje `.sops.yaml` w katalogu głównym repozytorium (`creation_rules` z `path_regex`).

### Sekrety — ściąga

**Instalacja (raz, bez sudo):**
```bash
mkdir -p ~/.local/bin ~/.config/sops/age
curl -sL https://github.com/getsops/sops/releases/download/v3.13.3/sops-v3.13.3.linux.amd64 -o ~/.local/bin/sops && chmod +x ~/.local/bin/sops
curl -sL https://github.com/FiloSottile/age/releases/download/v1.4.0/age-v1.4.0-linux-amd64.tar.gz -o /tmp/a.tgz && tar xzf /tmp/a.tgz -C /tmp age/age age/age-keygen && install -m755 /tmp/age/age /tmp/age/age-keygen ~/.local/bin/
age-keygen -o ~/.config/sops/age/keys.txt    # publiczny age1... wyślij opiekunowi
```

**Edycja `.env`:**
```bash
sops components/docker-prod/ansible/files/<app>/.env    # edytuj, zapisz (szyfruje sam)
git add -A && git commit -m "chore: secrets" && git push
```

**Nowa aplikacja (2 kroki — playbook wykryje ją sam):**
```bash
mkdir -p components/docker-prod/ansible/files/<app>     # + docker-compose.yml (${ZMIENNA})
sops components/docker-prod/ansible/files/<app>/.env    # opcjonalny sekret
git add -A && git commit -m "feat: add <app>" && git push
```

**Nowy członek (robi opiekun):**
```bash
# 1. GitHub → Settings → Collaborators → dodaj (Write)
# 2. nowa osoba: age-keygen → przysyła age1...
# 3. wklej age1... do .sops.yaml (reguła dev i prod)
sops updatekeys -y components/*/ansible/files/*/.env
git add -A && git commit -m "chore: add member key" && git push
```

**Offboarding / reset dostępu:**
```bash
# usuń age1... z .sops.yaml
sops updatekeys -y components/*/ansible/files/*/.env
# UWAGA: zrotuj sekrety, które ta osoba widziała
```

**Odzyskiwanie (utrata komputera / `.age-keys`):**
```bash
# .age-keys NIE ma w repo — regenerujesz klucze. Potrzebny 1 działający klucz odbiorcy (ci-runner z GitHub Secret).
export SOPS_AGE_KEY='<zawartość GitHub Secret SOPS_AGE_KEY>'
age-keygen -o ~/.config/sops/age/keys.txt        # nowy klucz osobisty
# podmień stare klucze w .sops.yaml na nowe (age1...)
sops updatekeys -y components/*/ansible/files/*/.env
git add -A && git commit -m "chore: rotate age keys" && git push
```

> Sekrety prod szyfruj tylko na odbiorców `docker-prod`, dev tylko na `docker-stag`.

### Ansible

Playbook komponentu (`components/docker-*/ansible/playbook.yml`) **sam wykrywa** aplikacje (katalogi z `docker-compose.yml`), odszyfrowuje każdy obecny `.env` **w locie** na kontrolerze (runner CI) przez `community.sops` i wgrywa go na maszynę z `mode: 0600`:

```yaml
- name: Decrypt and deploy each application .env file
  ansible.builtin.copy:
    content: "{{ lookup('community.sops.sops', files_root ~ '/' ~ item.item.path | dirname | basename ~ '/.env') }}"
    dest: "/opt/docker-project/{{ item.item.path | dirname | basename }}/.env"
    owner: root
    group: root
    mode: "0600"
  loop: "{{ env_stats.results }}"
  when: item.stat.exists
  no_log: true
```

Odszyfrowywanie wymaga zmiennej środowiskowej `SOPS_AGE_KEY` (w CI wstrzykiwanej z GitHub Secrets) lub pliku `~/.config/sops/age/keys.txt`.

### Prywatne klucze

Prywatne klucze age **nigdy** nie trafiają do repozytorium (są ignorowane przez `.gitignore`). Trzymaj je w menedżerze haseł / poza gitem. Klucz prywatny tożsamości `ci-runner` należy wstawić do GitHub Secrets jako `SOPS_AGE_KEY`.

## 🛡️ Bezpieczeństwo i Dobre Praktyki

- **Pliki stanu:** Pliki `*.tfstate` są rygorystycznie ignorowane w pliku `.gitignore`. Stan infrastruktury jest bezpiecznie przechowywany w zdalnym backendzie MinIO.
- **Hasła:** W repozytorium nie ma żadnych haseł w czystym tekście. Używamy wyłącznie wstrzykiwania sekretów z GitHuba jako zmiennych środowiskowych podczas pracy CI/CD.
