package Devscripts::Uscan::WatchSource::DefaultValues;

use strict;
use Exporter 'import';

our @EXPORT = ('$Default5');

our $Default5 = {
    dversionmangle => 'auto',
    uversionmangle => 'auto',
    filenamemangle => 'auto',
    versionregex   => '(?:@PACKAGE@)?@ANY_VERSION@@ARCHIVE_EXT@',
};

1;
