#!/usr/bin/env bash
# lynx-agent インストール/アップデートスクリプト
# 使い方: curl -fsSL https://raw.githubusercontent.com/kurebio/lynx-assets/main/install.sh | bash

set -euo pipefail

REPO="kurebio/lynx-assets"
INSTALL_DIR="${INSTALL_DIR:-/usr/local/bin}"
BIN_NAME="lynx-agent"

# 色付き出力
info()  { printf "\033[1;34m[INFO]\033[0m  %s\n" "$1"; }
error() { printf "\033[1;31m[ERROR]\033[0m %s\n" "$1" >&2; }
ok()    { printf "\033[1;32m[OK]\033[0m    %s\n" "$1"; }

# OS検出
detect_os() {
  local os
  os=$(uname -s)
  case "$os" in
    Linux)  echo "linux" ;;
    Darwin) echo "darwin" ;;
    *)
      error "未対応のOS: $os"
      exit 1
      ;;
  esac
}

# アーキテクチャ検出
detect_arch() {
  local arch
  arch=$(uname -m)
  case "$arch" in
    x86_64)          echo "x86_64" ;;
    aarch64 | arm64) echo "aarch64" ;;
    *)
      error "未対応のアーキテクチャ: $arch"
      exit 1
      ;;
  esac
}

# GitHub API から最新リリースのタグを取得
get_latest_version() {
  local url="https://api.github.com/repos/${REPO}/releases/latest"
  local tag

  tag=$(curl -fsSL "$url" | grep '"tag_name"' | head -1 | sed 's/.*"tag_name": *"\(.*\)".*/\1/')

  if [[ -z "$tag" ]]; then
    error "最新リリースの取得に失敗しました"
    exit 1
  fi
  echo "$tag"
}

# インストール済みバージョンを取得
get_installed_version() {
  local bin_path="${INSTALL_DIR}/${BIN_NAME}"
  if [[ -x "$bin_path" ]]; then
    # "lynx-agent x.y.z" 形式を想定
    local ver
    ver=$("$bin_path" --version 2>/dev/null | awk '{print $NF}' || true)
    if [[ -n "$ver" ]]; then
      echo "v${ver}"
      return
    fi
  fi
  echo ""
}

# メイン処理
main() {
  info "lynx-agent インストーラー"

  local os arch
  os=$(detect_os)
  arch=$(detect_arch)
  info "検出: OS=$os, Arch=$arch"

  # x86_64-darwin は未対応
  if [[ "$os" == "darwin" && "$arch" == "x86_64" ]]; then
    error "x86_64-darwin は現在サポートされていません"
    exit 1
  fi

  # 最新バージョン取得
  local latest
  latest=$(get_latest_version)
  info "最新バージョン: $latest"

  # インストール済みバージョンと比較
  local installed
  installed=$(get_installed_version)

  if [[ -n "$installed" && "$installed" == "$latest" ]]; then
    ok "既に最新バージョン ($latest) がインストールされています"
    exit 0
  fi

  if [[ -n "$installed" ]]; then
    info "アップデート: $installed → $latest"
  fi

  # アセット名を決定
  local asset_name="lynx-agent-${arch}-${os}"
  local download_url="https://github.com/${REPO}/releases/download/${latest}/${asset_name}"

  info "ダウンロード中: $asset_name"

  # 一時ファイルにダウンロード
  local tmpfile
  tmpfile=$(mktemp)
  trap 'rm -f "$tmpfile"' EXIT

  if ! curl -fsSL -o "$tmpfile" "$download_url"; then
    error "ダウンロードに失敗しました: $download_url"
    exit 1
  fi

  chmod +x "$tmpfile"

  # インストール先にコピー（必要に応じて sudo を使用）
  info "インストール先: ${INSTALL_DIR}/${BIN_NAME}"

  if [[ -w "$INSTALL_DIR" ]]; then
    mv "$tmpfile" "${INSTALL_DIR}/${BIN_NAME}"
  else
    sudo mv "$tmpfile" "${INSTALL_DIR}/${BIN_NAME}"
  fi

  ok "インストール完了: ${BIN_NAME} ${latest}"
}

main "$@"
