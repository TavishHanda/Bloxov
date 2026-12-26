// Stands in for Store.swift on a computer without StoreKit, to test bridge.c: it answers with what it was asked.
#include <stdlib.h>
#include <string.h>

static char *last;

void bloxov_store_ask(const char *text) {
	free(last);
	last = strdup(text);
}

char *bloxov_store_answer(void) {
	char *text = last;
	last = NULL;
	return text;
}
