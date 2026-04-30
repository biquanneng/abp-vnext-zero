#!/usr/bin/env bash
set -Eeuo pipefail

old_company_name="AbpCompanyName"
old_project_name="AbpZero"

excluded_names=(
  ".git"
  ".vs"
  ".idea"
  "bin"
  "obj"
  "node_modules"
  ".DS_Store"
)

text_file_extensions=(
  ".asax"
  ".config"
  ".cs"
  ".cshtml"
  ".csproj"
  ".DotSettings"
  ".json"
  ".md"
  ".props"
  ".ps1"
  ".sh"
  ".sln"
  ".targets"
  ".ts"
  ".xaml"
  ".xml"
  ".yml"
  ".yaml"
)

text_file_names=(
  ".dockerignore"
  ".editorconfig"
  ".gitattributes"
  ".gitignore"
  ".prettierrc"
  "Dockerfile"
  "LICENSE"
  "NuGet.Config"
)

template_directories=(
  "src"
  "test"
  "etc"
  "manifests"
)

template_files=(
  ".dockerignore"
  ".gitattributes"
  ".gitignore"
  ".gitlab-ci.yml"
  ".prettierrc"
  "AbpZero.sln"
  "AbpZero.sln.DotSettings"
  "Dockerfile"
  "LICENSE"
  "NuGet.Config"
  "README.md"
  "add-migration.ps1"
  "add-migration.sh"
  "azure-pipelines.yml"
  "remove-migration.ps1"
)

usage() {
  echo "Usage: $0 <ProjectName> [CompanyName]" >&2
  echo "Example: $0 OrderService Acme" >&2
}

fail() {
  echo "rename.sh: $*" >&2
  exit 1
}

contains_value() {
  local value="$1"
  shift

  local item
  for item in "$@"; do
    if [[ "$item" == "$value" ]]; then
      return 0
    fi
  done

  return 1
}

validate_name() {
  local label="$1"
  local value="$2"

  if [[ ! "$value" =~ ^[A-Z][A-Za-z0-9]*$ ]]; then
    fail "$label must match ^[A-Z][A-Za-z0-9]*$"
  fi
}

is_excluded_path() {
  local relative_path="${1#/}"
  local segment
  local old_ifs="$IFS"

  IFS="/"
  for segment in $relative_path; do
    if contains_value "$segment" "${excluded_names[@]}"; then
      IFS="$old_ifs"
      return 0
    fi
  done
  IFS="$old_ifs"

  return 1
}

is_text_template_file() {
  local file_path="$1"
  local file_name="${file_path##*/}"
  local extension=""

  if contains_value "$file_name" "${text_file_names[@]}"; then
    return 0
  fi

  if [[ "$file_name" == *.* ]]; then
    extension=".${file_name##*.}"
  fi

  contains_value "$extension" "${text_file_extensions[@]}"
}

copy_template_directory() {
  local relative_path="$1"
  local source_path="$source_root/$relative_path"
  local destination_path="$target_root/$relative_path"

  [[ -d "$source_path" ]] || return 0

  mkdir -p "$destination_path"

  while IFS= read -r -d "" entry; do
    local child_relative_path="${entry#"$source_path"/}"

    if is_excluded_path "$child_relative_path"; then
      continue
    fi

    local child_destination="$destination_path/$child_relative_path"
    if [[ -d "$entry" ]]; then
      mkdir -p "$child_destination"
    else
      mkdir -p "$(dirname "$child_destination")"
      cp -p "$entry" "$child_destination"
    fi
  done < <(find "$source_path" -mindepth 1 -print0)
}

copy_template_file() {
  local relative_path="$1"
  local source_path="$source_root/$relative_path"

  [[ -f "$source_path" ]] || return 0

  cp -p "$source_path" "$target_root/"
}

assert_template_input() {
  [[ ! -e "$target_root" ]] || fail "Target folder already exists: $target_root"

  local required_item
  for required_item in "src" "test" "AbpZero.sln"; do
    [[ -e "$source_root/$required_item" ]] || fail "Required template item is missing: $required_item"
  done
}

replace_template_text() {
  local file_path="$1"

  OLD_COMPANY_NAME="$old_company_name" \
    NEW_COMPANY_NAME="$company_name" \
    OLD_PROJECT_NAME="$old_project_name" \
    NEW_PROJECT_NAME="$project_name" \
    perl -0pi -e '
      BEGIN {
        $oldCompany = $ENV{"OLD_COMPANY_NAME"};
        $newCompany = $ENV{"NEW_COMPANY_NAME"};
        $oldProject = $ENV{"OLD_PROJECT_NAME"};
        $newProject = $ENV{"NEW_PROJECT_NAME"};
      }
      s/\Q$oldCompany\E/$newCompany/g;
      s/\Q$oldProject\E/$newProject/g;
    ' "$file_path"
}

rename_path_name() {
  local path="$1"
  local name="${path##*/}"
  local parent="${path%/*}"
  local new_name="${name//$old_company_name/$company_name}"
  new_name="${new_name//$old_project_name/$project_name}"

  if [[ "$new_name" != "$name" ]]; then
    mv "$path" "$parent/$new_name"
    echo "$path"
  fi
}

rename_template_project() {
  local root_path="$1"

  echo "[$root_path] Start rename directories..."
  while IFS= read -r -d "" directory_path; do
    local directory_name="${directory_path##*/}"
    if [[ "$directory_name" == *"$old_company_name"* || "$directory_name" == *"$old_project_name"* ]]; then
      echo "directory $(rename_path_name "$directory_path")"
    fi
  done < <(find "$root_path" -depth -type d -print0)

  echo "[$root_path] Start replace file content..."
  while IFS= read -r -d "" file_path; do
    local relative_path="${file_path#"$root_path"/}"
    if is_excluded_path "$relative_path" || ! is_text_template_file "$file_path"; then
      continue
    fi

    if grep -q -F -e "$old_company_name" -e "$old_project_name" "$file_path"; then
      replace_template_text "$file_path"
      echo "file(change text) $file_path"
    fi
  done < <(find "$root_path" -type f -print0)

  echo "[$root_path] Start rename files..."
  while IFS= read -r -d "" file_path; do
    local file_name="${file_path##*/}"
    local relative_path="${file_path#"$root_path"/}"
    if is_excluded_path "$relative_path"; then
      continue
    fi

    if [[ "$file_name" == *"$old_company_name"* || "$file_name" == *"$old_project_name"* ]]; then
      echo "file(change name) $(rename_path_name "$file_path")"
    fi
  done < <(find "$root_path" -depth -type f -print0)
}

assert_no_remaining_placeholders() {
  local root_path="$1"
  local remaining_count=0

  while IFS= read -r -d "" path; do
    local relative_path="${path#"$root_path"/}"
    if is_excluded_path "$relative_path"; then
      continue
    fi

    if [[ "${path##*/}" == *"$old_company_name"* || "${path##*/}" == *"$old_project_name"* ]]; then
      echo "$path" >&2
      remaining_count=$((remaining_count + 1))
      [[ "$remaining_count" -ge 20 ]] && break
    fi

    if [[ -f "$path" ]] && is_text_template_file "$path"; then
      while IFS= read -r match; do
        echo "$match" >&2
        remaining_count=$((remaining_count + 1))
        [[ "$remaining_count" -ge 20 ]] && break
      done < <(grep -n -F -e "$old_company_name" -e "$old_project_name" "$path" || true)
      [[ "$remaining_count" -ge 20 ]] && break
    fi
  done < <(find "$root_path" -print0)

  [[ "$remaining_count" -eq 0 ]] || fail "Template placeholders remain after rename"
}

if [[ $# -lt 1 || $# -gt 2 ]]; then
  usage
  exit 1
fi

project_name="$1"
company_name="${2:-}"

validate_name "ProjectName" "$project_name"
if [[ -n "$company_name" ]]; then
  validate_name "CompanyName" "$company_name"
fi

source_root="$(pwd)"
if [[ -z "$company_name" ]]; then
  new_root="$project_name"
else
  new_root="$company_name.$project_name"
fi
target_root="$source_root/$new_root"

assert_template_input

echo "Start copy template..."
echo "The New Project: $new_root"

mkdir "$target_root"

for relative_path in "${template_directories[@]}"; do
  copy_template_directory "$relative_path"
done

for relative_path in "${template_files[@]}"; do
  copy_template_file "$relative_path"
done

rename_template_project "$target_root"
assert_no_remaining_placeholders "$target_root"
