extends RefCounted
## Caminhos de arquivos do usuario. Em execucoes de teste (cena ou script de res://tests/ ou
## res://scripts/tests/ na linha de comando) todo arquivo user:// vira user://test_<nome>, para
## que testes headless e gravacoes de video nunca leiam nem gravem as opcoes reais do criador.

static var _test_run_cached := -1
static var _seeded := {}

static func is_test_run() -> bool:
	if _test_run_cached < 0:
		_test_run_cached = 0
		for a in OS.get_cmdline_args():
			if a.begins_with("res://tests/") or a.begins_with("res://scripts/tests/"):
				_test_run_cached = 1
				break
	return _test_run_cached == 1

static func resolve(path: String) -> String:
	if is_test_run() and path.begins_with("user://") and not path.begins_with("user://test_"):
		var test_path := "user://test_" + path.substr(7)
		# Primeiro uso em cada execucao de teste: copia o arquivo real (so leitura) para o teste usar
		# as escolhas atuais do criador (personagem, cores). O arquivo real nunca e gravado.
		if not _seeded.has(test_path) and FileAccess.file_exists(path):
			_seeded[test_path] = true
			var data := FileAccess.get_file_as_bytes(path)
			var f := FileAccess.open(test_path, FileAccess.WRITE)
			if f != null:
				f.store_buffer(data)
				f.close()
		return test_path
	return path
