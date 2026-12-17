.PHONY: all clean

all:
	$(MAKE) -C src
	cp src/myp ./myp

clean:
	$(MAKE) -C src clean
	rm -f ./myp