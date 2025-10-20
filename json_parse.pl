use strict;
use warnings;

use Data::Dumper;


my $DEBUG = 1;

my $CONST_GOTO_PREV = 31337;

my $output;
my $current_token = '';
my $g_pos = 0;
my $current_state = \&state_main;
my @prev_state_stack = ();

my @token_pile = ();

my %context_names = (
	\&state_main => 'MAIN',
	\&state_string => 'STRING',
	\&state_string_escape => 'STRING_ESCAPE',
	\&state_number => 'NUMBER',
);

my %equivalent_states = (
	\&state_string => {\&state_string_escape => 1},
);

while (<STDIN>) {
	print "\nParsing line: $_\n" if $DEBUG;

	for my $char (split //) {
		print "($char)" if $DEBUG;
		++$g_pos;

		my ($next_state, $output_char) = &$current_state($char);
		$current_token .= $output_char if defined $output_char;

		#$state_switch = $state_switch || ($next_state != $current_state && !is_equivalent_state($next_state, $current_state));
		my $state_switch = $next_state != $current_state;

		if ($state_switch) {
			if ($next_state == $CONST_GOTO_PREV) {
				if (@prev_state_stack <= 0) {
					print Dumper \@token_pile if $DEBUG;
					print "\n\nState stack emptied at pos $g_pos ($char)... that's not valid json!\n";
					exit 4;
				}
				$next_state = pop @prev_state_stack;
			} else {
				push @prev_state_stack, $current_state;
			}

			my $prev_state = $current_state;
			$current_state = $next_state;

			print " <<< Switching state ($context_names{$prev_state} --> $context_names{$current_state}) >>>" if $DEBUG;
			if ($prev_state != \&state_main && !is_equivalent_state($current_state, $prev_state)) {
				push @token_pile, {
					'TYPE' => $context_names{$prev_state},
					'VALUE' => $current_token
				};
				$current_token = '';
			}
		}

		if ($DEBUG) {
			print " --Current context: $context_names{$current_state}" unless $state_switch;
			print " --Current token: $current_token" if $current_token;
			print "\n";
		}
	}
}

if ($current_state != \&state_main || @prev_state_stack != 0) {
	print "\nPARSE ERROR: Didn't close your json, eh?\n";
	exit 4;
}

print "=== DONE ===\n";
print Dumper \@token_pile if $DEBUG;
print Dumper \@prev_state_stack;


####
## STATE subs work with char at a time
####

sub its_an_err {
	print "\n\nInvalid bullshit detected\nChar: $_[0]\nPos: $g_pos\n";
	exit 4;
}

sub state_main {
	return (\&state_string) if $_[0] eq '"';
	return (\&state_number, $_[0]) if $_[0] =~ /^[\-+0-9.]$/;
	return (\&state_main) if $_[0] =~ /^\s$/;
	its_an_err($_[0]);
}

sub state_string {
	return (\&state_string, '\n') if $_[0] eq "\n";
	return (\&state_string_escape) if $_[0] eq '\\';
	return (\&state_string, $_[0]) unless $_[0] eq '"';
	return ($CONST_GOTO_PREV);
}

sub state_string_escape {
	return ($CONST_GOTO_PREV, $_[0]);
}

sub state_number {
	return (\&state_number, $_[0]) if $_[0] =~ /^[0-9.]$/;
	return ($CONST_GOTO_PREV) if $_[0] =~ /^\s$/;
	its_an_err($_[0]);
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

