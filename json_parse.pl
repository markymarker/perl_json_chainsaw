use strict;
use warnings;

use Data::Dumper;


my $DEBUG = 1;

my $output;
my $current_token = '';
my $g_pos = 0;
my $current_state = \&state_main;
my $prev_state = $current_state;

my @token_pile = ();

my %context_names = (
	\&state_main => 'MAIN',
	\&state_string => 'STRING',
	\&state_string_escape => 'STRING_ESCAPE',
);

my %equivalent_states = (
	\&state_string => {\&state_string_escape => 1},
);

while (<STDIN>) {
	print "\nParsing line: $_\n" if $DEBUG;

	for my $char (split //) {
		my ($next_state, $output_char) = &$current_state($char);
		$prev_state = $current_state;
		$current_state = $next_state;
		$current_token .= $output_char if defined $output_char;

		print "($char)" if $DEBUG;

		my $state_switch = $current_state != $prev_state && !is_equivalent_state($current_state, $prev_state);
		if ($state_switch) {
			print " <<< Switching state ($context_names{$prev_state} --> $context_names{$current_state}) >>>\n" if $DEBUG;
			if ($prev_state != \&state_main) {
				push @token_pile, {
					'TYPE' => $context_names{$prev_state},
					'VALUE' => $current_token
				};
				$current_token = '';
			}
		}

		if ($DEBUG && !$state_switch) {
			print " --Current context: $context_names{$current_state}";
			print " --Current token: $current_token\n";
		}
	}

	#print "Current context: $context_names{$current_state}\n" if $DEBUG;
	#print "Current token: $current_token\n" if $DEBUG;
}

print Dumper @token_pile if $DEBUG;


####
## STATE subs work with char at a time
####

sub its_an_err {
	print "Invalid bullshit detected\nChar: $_[0]\nPos: $g_pos\n";
	exit 4;
}

sub state_main {
	return (\&state_string) if $_[0] eq '"';
	return (\&state_main) if $_[0] =~ /\s/;
	its_an_err($_[0]);
}

sub state_string {
	return (\&state_string, '\n') if $_[0] eq "\n";
	return (\&state_string_escape) if $_[0] eq '\\';
	return (\&state_string, $_[0]) unless $_[0] eq '"';
	return (\&state_main);
}

sub state_string_escape {
	return (\&state_string, $_[0]);
}


####
## HELPER subs are helpful
####

sub is_equivalent_state {
	my ($this_state, $other_state) = @_;
	my $eq_def = $equivalent_states{$this_state} // $equivalent_states{$other_state};
	return 0 unless defined $eq_def;
	return defined $eq_def->{$other_state} || defined $eq_def->{$this_state} || 0;
}

