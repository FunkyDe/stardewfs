#include <expat.h>
#include <libxml/xmlreader.h>
#include <stdio.h>

void filler_do_nothing() {
    xmlDocPtr doc;
    xmlTextReaderPtr reader = xmlNewTextReaderFilename("save.xml");
    XML_Parser parser = XML_ParserCreate(NULL);
    printf("yuppers\n");
}
