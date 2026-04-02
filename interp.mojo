from sys import argv
from os import path
from cleneshade.ceapi import CleneshadeAPI

fn main():
    try:
        # Check if any arguments were passed
        if len(argv()) < 2:
            print("no file opened.")
            return

        var file_to_run = argv()[1]

        # Verify the file exists
        if not path.exists(file_to_run):
            print("Error: File '" + file_to_run + "' not found.")
            return

        # Initialize the Mojo API and execute
        var api = CleneshadeAPI()
        api.translate_and_run(file_to_run)
        
    except e:
        # Catch errors from the throw_error method
        pass
